#!/usr/bin/env python3
"""Build-limit variants on top of the GL-0 paper curve. Standard library only.

Reads docs/plans/build-limits.json, takes income and stage times from
growth-curve.json through curve.evaluate, and plays a fixed paper bot through
each variant: at every stage entry, every stage midpoint and the end it builds
its body under the variant's limit, pays what the variant charges, then buys
levels. Writes docs/evidence/growth/build-limits.md and prints it.

Exit 0 = ran (a variant that breaks its own rules is a finding, not an error);
exit 1 with --strict if any variant check fails; exit 2 = bad data.
This tool neither imports nor changes the game.
"""
import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import curve  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
PATHS = curve.PATHS
BUDGET_KEY = 'parts_budget'


def row_at(ledger, t):
    last = ledger[0]
    for row in ledger:
        if row['minute'] > t:
            break
        last = row
    return last


def part_price(cfg, variant, pid):
    table = variant.get('price_by_points')
    part = cfg['parts'][pid]
    return table[str(part['points'])] if table else part['price']


def level_price(cfg, variant, pid, level, ingrained=False):
    rule = variant['levels']
    base = part_price(cfg, variant, pid)
    cost = base * (2 ** level if rule['formula'] == 'pow2' else level + 1) * rule.get('scale', 1)
    return cost * (rule.get('ingrained_scale', 1) if ingrained else 1)


def points_of(cfg, variant, state, pid):
    points = cfg['parts'][pid]['points']
    if pid in state['ingrained']:
        points = max(0, points - variant['ingrain']['discount'])
    return points


def upkeep(cfg, worn):
    return sum(cfg['parts'][p]['upkeep'] for p in worn)


def load(cfg, worn):
    return sum(cfg['parts'][p]['mass'] for p in worn)


def burn(cap, state, u):
    return cap['burn_per_min'] * (1 + u / 100) * (1 - cap['gut_saving'] * state['gut'])


def excess(cap, state, mass):
    return max(0, mass - cap['free'] - cap['per_muscle'] * state['muscle'])


def seats(cap, state, stage, region):
    return sum(step.get(region, 0) for step in cap['seats'][:stage + 1]) + state['seats'].get(region, 0)


def fits(cfg, variant, state, stages, stage, worn, pid):
    part = cfg['parts'][pid]
    cap = variant['cap']
    if 'mouth' in part['tags'] and any('mouth' in cfg['parts'][p]['tags'] for p in worn):
        return False
    if cap['type'] == 'points':
        return sum(points_of(cfg, variant, state, p) for p in worn + [pid]) <= stages[stage][BUDGET_KEY]
    if cap['type'] == 'slots':
        return sum(cfg['parts'][p]['region'] == part['region'] for p in worn) < seats(cap, state, stage, part['region'])
    if cap['type'] == 'upkeep':
        stomach = cap['stomach_base'] + cap['stomach_per_stage'] * stage
        return cap['usable'] * stomach / burn(cap, state, upkeep(cfg, worn + [pid])) >= cap['leash_min']
    if cap['type'] == 'load':
        return excess(cap, state, load(cfg, worn + [pid])) <= cap['comfort']
    raise ValueError('unknown cap type ' + cap['type'])


def build(cfg, variant, state, stages, stage, library, wish, pay):
    """Wear the wish list in order. Returns worn, did-not-fit, could-not-pay."""
    worn, skipped, short = [], [], []
    order = wish[:4] + [p for p in state['ingrained'] if p not in wish[:4]] + wish[4:]
    for entry in order:
        pid = next((p for p in entry.split('|') if p in library), None)
        if pid is None or pid in worn:
            continue
        if not fits(cfg, variant, state, stages, stage, worn, pid):
            skipped.append(pid)
            continue
        if variant['buy_parts'] and pid not in state['owned']:
            cost = part_price(cfg, variant, pid)
            if not pay or cost > state['balance']:
                short.append(pid)
                continue
            spend(state, cost)
            state['owned'].add(pid)
        worn.append(pid)
    return worn, skipped, short


def spend(state, cost):
    state['balance'] -= cost
    state['spent'] += cost


def sink_price(sink, count):
    return sink['base'] * 2 ** count if sink['growth'] == 'pow2' else sink['base'] + sink['step'] * count


def buy_sink(variant, state, stage, skipped, cfg):
    """One step of the variant's own capacity purchase, if a wished part did not fit."""
    sink = variant.get('sink')
    cap = variant['cap']
    if not sink or not skipped:
        return False
    first = skipped[0]
    keep = part_price(cfg, variant, first) if variant['buy_parts'] and first not in state['owned'] else 0
    if sink['kind'] == 'seat':
        if state['nseats'] >= cap['extra_max']:
            return False
        cost = sink_price(sink, state['nseats'])
        if cost + keep > state['balance']:
            return False
        region = cfg['parts'][skipped[0]]['region']
        state['seats'][region] = state['seats'].get(region, 0) + 1
        state['nseats'] += 1
    elif sink['kind'] == 'gut':
        if state['gut'] >= cap['gut_max']:
            return False
        cost = sink_price(sink, state['gut'])
        if cost + keep > state['balance']:
            return False
        state['gut'] += 1
    else:
        if state['muscle'] >= cap['muscle_per_stage'] * (stage + 1):
            return False
        cost = sink_price(sink, state['muscle'])
        if cost + keep > state['balance']:
            return False
        state['muscle'] += 1
    spend(state, cost)
    return True


def level_cap(variant, state, stage, pid):
    rule = variant['levels']
    return min(5, stage + 1 + rule.get('cap_offset', 0) + (rule.get('ingrained_cap_bonus', 0) if pid in state['ingrained'] else 0))


def level_wants(cfg, variant, state, stage, worn, tag):
    out = []
    for pid in worn:
        if tag in cfg['parts'][pid]['tags']:
            level = state['level'].get(pid, 1)
            if level < level_cap(variant, state, stage, pid):
                out.append((level_price(cfg, variant, pid, level, pid in state['ingrained']), pid))
    return sorted(out)


def simulate(cfg, variant, path, base, policy='depth'):
    stages = base['stages']
    ledger = base['paths'][path]['ledger']
    unlocks = base['paths'][path]['unlocks']
    end = base['end']
    tag = cfg['relevant'][path]
    wishes = cfg['wish'][path]
    state = {'balance': 0, 'spent': 0, 'owned': set(cfg['free_parts']), 'level': {}, 'gut': 0,
             'seats': {}, 'nseats': 0, 'muscle': 0, 'ingrained': []}
    marks = []
    for s in range(6):
        stop = unlocks[s + 1] if s < 5 else end
        marks += [(s, unlocks[s], True), (s, (unlocks[s] + stop) / 2, False)]
    marks.append((5, end, False))
    previous = 0
    records = [None] * 6
    shortfalls = []
    last_main, last_voice = [], []
    for stage, t, entry in marks:
        row = row_at(ledger, t)
        state['balance'] += row['dna_total'] - previous
        previous = row['dna_total']
        library = cfg['library'][path][:row['parts_owned']]
        rule = variant.get('ingrain')
        if rule and entry and stage >= 1:
            fee = rule['reroll_price_per_stage'] * (stage + 1)
            if fee <= state['balance']:
                spend(state, fee)
            pool = [p for p in last_main[4:] if tag in cfg['parts'][p]['tags'] and p not in state['ingrained']]
            other = [p for p in last_voice if 'voice' in cfg['parts'][p]['tags'] and p not in state['ingrained']]
            if path == 'hunter' and stage == rule.get('hunter_fixes_voice_at_stage') and other:
                pool = other[:1] + pool  # the fighter spends this generation's free trait on its voice
            if pool:
                state['ingrained'].append(pool[0])
            second = pool[1:]
            cost = rule['second_price_per_stage'] * (stage + 1)
            if second and cost <= state['balance']:
                spend(state, cost)
                state['ingrained'].append(second[0])
        pay = 'fixed_spend' not in variant
        while True:
            main, skipped, short = build(cfg, variant, state, stages, stage, library, wishes['main'], pay)
            if not buy_sink(variant, state, stage, skipped, cfg):
                break
        voice = build(cfg, variant, state, stages, stage, library, wishes['voice'], pay)[0] if 'voice' in wishes else main
        if short and entry:
            shortfalls.append((stage, short))
        if variant['buy_parts'] and policy == 'breadth':
            for pid in library:
                cost = part_price(cfg, variant, pid)
                if pid not in state['owned'] and cost <= state['balance']:
                    spend(state, cost)
                    state['owned'].add(pid)
        while variant.get('levels'):
            wants = level_wants(cfg, variant, state, stage, main, tag)
            if not wants or wants[0][0] > state['balance']:
                break
            spend(state, wants[0][0])
            state['level'][wants[0][1]] = state['level'].get(wants[0][1], 1) + 1
        last_main, last_voice = main, voice
        weapon = lambda worn: sum(cfg['parts'][p]['points'] for p in worn if 'weapon' in cfg['parts'][p]['tags'])
        relevant = [p for p in main if tag in cfg['parts'][p]['tags']]
        records[stage] = {
            'main': main, 'voice': voice,
            'worn_points': sum(cfg['parts'][p]['points'] for p in main),
            'library_points': sum(cfg['parts'][p]['points'] for p in library),
            'relevant_points': sum(cfg['parts'][p]['points'] for p in relevant),
            'mean_level': sum(state['level'].get(p, 1) for p in relevant) / max(1, len(relevant)),
            'top_level': max([state['level'].get(p, 1) for p in relevant] or [1]),
            'has_voice': any('voice' in cfg['parts'][p]['tags'] for p in voice),
            'voice_weapon_share': min(1, weapon(voice) / weapon(main)) if weapon(main) else 1,
            'upkeep': upkeep(cfg, main), 'load': load(cfg, main),
            'gut': state['gut'], 'muscle': state['muscle'], 'nseats': state['nseats'],
            'ingrained': list(state['ingrained']), 'balance': state['balance'],
        }
    if 'fixed_spend' in variant:
        state['spent'] = variant['fixed_spend']
        state['balance'] = previous - variant['fixed_spend']
    remaining = 0
    if variant.get('levels'):
        for pid in last_main:
            if tag in cfg['parts'][pid]['tags']:
                for level in range(state['level'].get(pid, 1), level_cap(variant, state, 5, pid)):
                    remaining += level_price(cfg, variant, pid, level, pid in state['ingrained'])
    if variant['buy_parts']:
        remaining += sum(part_price(cfg, variant, p) for p in cfg['library'][path] if p not in state['owned'])
    stretched = [0.0]
    for s in range(5):
        stretched.append(stretched[-1] + (unlocks[s + 1] - unlocks[s]) * stretch(variant, path, s, records[s], state))
    return {'lifetime': previous, 'spent': state['spent'], 'unspent': state['balance'], 'remaining': remaining,
            'demand_ratio': (state['spent'] + remaining) / previous, 'owned': len(state['owned']),
            'records': records, 'shortfalls': shortfalls, 'times': stretched, 'base_times': unlocks}


def stretch(variant, path, stage, record, state):
    """How much longer a stage takes than the curve says, from the body worn in it."""
    rule = variant.get('time')
    if not rule:
        return 1.0
    cap = variant['cap']
    if rule['kind'] == 'forage':
        uncovered = 1 - rule['coverage'][path][stage]
        eat = lambda u, gut: cap['burn_per_min'] * (1 + u / 100) * (1 - cap['gut_saving'] * gut) * uncovered / rule['graze_points_per_min']
        return 1 + eat(record['upkeep'], record['gut']) - eat(0, 0)
    over = max(0, record['load'] - cap['free'] - cap['per_muscle'] * record['muscle'])
    return 1 + rule['travel_share'] * (1 / (1 - rule['pace_loss_per_point'] * over) - 1)


def judge(cfg, variant, results, base):
    target = cfg['targets']
    stages = base['stages']
    checks = []
    def check(name, passed, detail):
        checks.append({'name': name, 'passed': bool(passed), 'detail': detail})
    hunter, friend = results['hunter'], results['befriender']
    late = range(2, 6)
    ok = all(abs(r['times'][i] - stages[i]['target_min']) <= stages[i]['target_min'] * target['stage_tolerance'] for r in results.values() for i in range(1, 6))
    check('stage times', ok, 'stage-ups within ±15 % of target: fighter ' + '/'.join(f'{t:.0f}' for t in hunter['times'][1:]) + ', befriender ' + '/'.join(f'{t:.0f}' for t in friend['times'][1:]))
    worst = max(curve.relative_gap(hunter['times'][i], friend['times'][i]) for i in range(1, 6))
    check('stage parity', worst <= target['stage_parity'], f'stage-time parity: worst gap {worst:.1%}; maximum 10 %')
    check('DNA not dead', all(r['unspent'] <= target['unspent_max_share'] * r['lifetime'] for r in results.values()),
          f'unspent DNA: fighter {hunter["unspent"]:.0f}, befriender {friend["unspent"]:.0f} of {hunter["lifetime"]:.0f}; maximum 15 %')
    means = [r['records'][5]['mean_level'] for r in results.values()]
    check('DNA is a choice', all(target['final_level_min'] <= m <= target['final_level_max'] for m in means),
          f'mean level of the path\'s own organs at the end: fighter {means[0]:.1f}, befriender {means[1]:.1f} of 5; window {target["final_level_min"]}–{target["final_level_max"]} (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned {hunter["demand_ratio"]:.1f} and {friend["demand_ratio"]:.1f}')
    gap = curve.relative_gap(hunter['spent'], friend['spent'])
    check('spend parity', gap <= target['spend_parity'], f'DNA spent: fighter {hunter["spent"]:.0f}, befriender {friend["spent"]:.0f}; gap {gap:.1%}; maximum 15 %')
    short = {p: r['shortfalls'] for p, r in results.items() if r['shortfalls']}
    check('no unwearable find', not short, 'no part of the bot\'s body waits on DNA at a stage entry' + (': ' + json.dumps(short) if short else ''))
    voice = [hunter['records'][s] for s in late]
    check('5-note voice (A210)', all(r['has_voice'] and r['voice_weapon_share'] >= target['voice_weapon_share_min'] for r in voice),
          'fighter voice outing S3–S6: voice ' + '/'.join('yes' if r['has_voice'] else 'no' for r in voice) + '; weapon points kept ' + '/'.join(f'{r["voice_weapon_share"]:.0%}' for r in voice) + '; minimum 50 %')
    shares = {p: [r['records'][s]['worn_points'] / r['records'][s]['library_points'] for s in late] for p, r in results.items()}
    check('pinch', all(target['worn_share_min'] <= x <= target['worn_share_max'] for v in shares.values() for x in v),
          'share of the library worn S3–S6: fighter ' + '/'.join(f'{x:.0%}' for x in shares['hunter']) + ', befriender ' + '/'.join(f'{x:.0%}' for x in shares['befriender']) + '; window {:.0%}–{:.0%}'.format(target['worn_share_min'], target['worn_share_max']))
    gaps = [curve.relative_gap(hunter['records'][s]['relevant_points'], friend['records'][s]['relevant_points']) for s in late]
    check('path parity', max(gaps) <= target['relevant_parity'],
          'weapon points worn by the fighter vs social points worn by the befriender S3–S6: ' + ', '.join(f'{hunter["records"][s]["relevant_points"]} vs {friend["records"][s]["relevant_points"]}' for s in late) + f'; worst gap {max(gaps):.0%}; maximum 25 %')
    return checks


def run(cfg, base):
    out = []
    for variant in cfg['variants']:
        results = {p: simulate(cfg, variant, p, base) for p in PATHS}
        wide = {p: simulate(cfg, variant, p, base, 'breadth') for p in PATHS} if variant['buy_parts'] else None
        out.append({'variant': variant, 'results': results, 'breadth': wide, 'checks': judge(cfg, variant, results, base)})
    return out


def load_base(curve_path):
    data = json.loads(curve_path.read_text())
    result = curve.evaluate(data)
    result['stages'] = data['stages']
    result['end'] = data['duration_min']
    result['base_pass'] = sum(c['passed'] for c in result['checks'])
    result['base_total'] = len(result['checks'])
    return result


def report(cfg, base, runs):
    lines = ['# Build-limit variants on the GL-0 paper curve', '',
             'Inputs: [build-limits.json](../../plans/build-limits.json) on top of [growth-curve.json](../../plans/growth-curve.json). Plan: [build-limits.md](../../plans/build-limits.md).',
             'Run: `python3 tools/growth/limits.py`. Every number is a starting value [S]. This is a fixed paper bot, not a playthrough.', '',
             f'Base curve: **{base["base_pass"]} of {base["base_total"]} GL-0 checks pass**. No variant changes a DNA source or a threshold, so that result holds for all of them; the stage times below add each variant\'s own slowdown.', '',
             '## Summary', '',
             '| Variant | Own rules passed | Unspent DNA, fighter / befriender | DNA wanted ÷ earned | Stage-ups S2–S6, fighter (min) | Stage-ups S2–S6, befriender (min) |',
             '|---|---:|---|---|---|---|']
    for item in runs:
        v, r = item['variant'], item['results']
        passed = sum(c['passed'] for c in item['checks'])
        lines.append(f'| {v["id"]} {v["name"]} | {passed} of {len(item["checks"])} | {r["hunter"]["unspent"]:.0f} / {r["befriender"]["unspent"]:.0f} | {r["hunter"]["demand_ratio"]:.2f} / {r["befriender"]["demand_ratio"]:.2f} | '
                     + ' / '.join(f'{t:.0f}' for t in r['hunter']['times'][1:]) + ' | ' + ' / '.join(f'{t:.0f}' for t in r['befriender']['times'][1:]) + ' |')
    lines += ['', 'Targets for the stage-ups: 11 / 65 / 150 / 240 / 345 min, each ±15 %, the two paths within 10 % of each other.', '']
    for item in runs:
        v, r = item['variant'], item['results']
        lines += [f'## {v["id"]} {v["name"]}', '']
        if v.get('note'):
            lines += [v['note'], '']
        lines += [f'- **{"PASS" if c["passed"] else "FAIL"}** {c["detail"]}' for c in item['checks']]
        lines += ['', '| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |', '|---|---|---|---|---|---:|---:|---|---|']
        for s in range(6):
            for p in PATHS:
                rec = r[p]['records'][s]
                bought = ', '.join(f'{k} {rec[k]}' for k in ('gut', 'muscle', 'nseats') if rec[k]) or '-'
                lines.append(f'| S{s+1} | {"fighter" if p == "hunter" else p} | {", ".join(rec["main"])} | {rec["worn_points"]} / {rec["library_points"]} | {rec["mean_level"]:.1f} / {rec["top_level"]} | {rec["upkeep"]:.0f} | {rec["load"]:.1f} | {bought} | {", ".join(rec["ingrained"]) or "-"} |')
        if item['breadth']:
            lines += ['', 'The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):', '',
                      '| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |', '|---|---|---|']
            for p in PATHS:
                a, b = r[p], item['breadth'][p]
                lines.append(f'| {"fighter" if p == "hunter" else p} | {a["owned"]}, level {a["records"][5]["top_level"]} (mean {a["records"][5]["mean_level"]:.1f}), {a["unspent"]:.0f} | {b["owned"]}, level {b["records"][5]["top_level"]} (mean {b["records"][5]["mean_level"]:.1f}), {b["unspent"]:.0f} |')
        lines.append('')
    lines += ['## Limits of this test', '',
              '- One fixed wish order per path. A real player mixes; the bot shows whether the limit binds, not what is fun.',
              '- Part ids, regions, masses and upkeeps are authored for this test. The curve\'s own part ids are symbolic.',
              '- The bot spends at stage entries, stage midpoints and the end, with a nest assumed at each.',
              '- "DNA wanted" counts the parts in the library and the levels of the bot\'s own organs up to the stage cap. It leaves out size, repainting and anything the variant does not price.',
              '- Fight strength and bond speed are not simulated: "path parity" compares points worn, not win rates.', '']
    return '\n'.join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data', type=Path, default=ROOT / 'docs/plans/build-limits.json')
    parser.add_argument('--curve', type=Path, default=None)
    parser.add_argument('--output', type=Path, default=ROOT / 'docs/evidence/growth/build-limits.md')
    parser.add_argument('--strict', action='store_true')
    args = parser.parse_args(argv)
    try:
        cfg = json.loads(args.data.read_text())
        base = load_base(args.curve or args.data.parent / cfg['base_curve'])
        runs = run(cfg, base)
    except (OSError, ValueError, KeyError, TypeError, IndexError, ZeroDivisionError) as exc:
        print(f'Invalid build-limit data: {exc}', file=sys.stderr)
        return 2
    content = report(cfg, base, runs)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(content)
    print(content)
    return int(args.strict and any(not c['passed'] for item in runs for c in item['checks']))


if __name__ == '__main__':
    sys.exit(main())
