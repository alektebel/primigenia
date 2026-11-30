#!/usr/bin/env python3
"""GL-0 paper ledger, standard library only. Exit 0=pass, 1=rule breaks, 2=bad data.

Run from any directory. This tool neither imports nor changes the game.
"""
import argparse
import csv
from html import escape
import json
import math
from pathlib import Path
import sys
import textwrap

ROOT = Path(__file__).resolve().parents[2]
PATHS = ('hunter', 'befriender')


def relative_gap(a, b):
    """Symmetric, conservative parity: difference / smaller value."""
    return abs(a-b)/min(a,b) if min(a,b)>0 else (0 if a==b else math.inf)


def gaps(times, end):
    marks = [0] + sorted(set(t for t in times if 0 < t < end)) + [end]
    return [b-a for a,b in zip(marks, marks[1:])]


def source_dna(data, sources, tier):
    if tier not in data['tier_multipliers']:
        raise ValueError(f'unknown tier {tier}')
    total = 0
    for source, count in sources.items():
        if source not in data['dna_sources'] or not isinstance(count, (int,float)) or count<0 or not math.isfinite(count):
            raise ValueError(f'invalid DNA source/count: {source}={count}')
        multiplier = data['tier_multipliers'][tier] if source in data['source_rules']['tiered'] else 1
        total += data['dna_sources'][source]*count*multiplier
    return total


def validate(data):
    if data['schema_version'] != 1:
        raise ValueError('unsupported schema version')
    end=data['duration_min']
    if not isinstance(end,int) or end<=0:
        raise ValueError('duration_min must be a positive whole minute')
    for values in (data['dna_sources'],data['tier_multipliers']):
        if any(not isinstance(v,(int,float)) or not math.isfinite(v) or v<0 for v in values.values()):
            raise ValueError('DNA rates and multipliers must be finite and nonnegative')
    stages=data['stages']
    if [s['id'] for s in stages] != [f'S{i}' for i in range(1,7)]:
        raise ValueError('exactly six ordered stages S1–S6 required')
    previous=-1
    for stage in stages:
        threshold=stage['lifetime_dna_threshold']
        if not math.isfinite(threshold) or threshold<=previous:
            raise ValueError('lifetime thresholds must be strictly increasing')
        previous=threshold
    times=[r['minute'] for r in data['rows']]
    if times!=sorted(set(times)) or any(not math.isfinite(t) or t<0 for t in times):
        raise ValueError('minute rows must be finite, unique, nonnegative and sorted')
    if not set(range(end+1)).issubset(times):
        raise ValueError('missing whole-minute bucket')
    for row in data['rows']:
        for event in row['events']:
            if event['kind'] not in ('small','medium','big'):
                raise ValueError('unknown reward size')
            if not isinstance(event['label'],str):
                raise ValueError('event label must be text')
            source_dna(data,event.get('shared_sources',{}),event.get('tier','easy'))
            if 'encounter' in event:
                c=event['encounter']
                for path in PATHS:
                    source_dna(data,c[path+'_sources'],c['tier'])
            if event.get('spend',0)<0:
                raise ValueError('spending must not be negative')


def evaluate(data):
    validate(data)
    end=data['duration_min']; stages=data['stages']; rules=data['rules']
    checks=[]
    def check(name, passed, detail):
        checks.append({'name':name,'passed':bool(passed),'detail':detail})
    check('duration',rules['main_path_min_min']<=end<=rules['main_path_max_min'],f'main path {end} min ({end/60:.2f} h); required 360–600 min')
    check('row bounds',data['rows'][-1]['minute']<=end,'all minute buckets lie within main path')
    check('starter threshold',stages[0]['lifetime_dna_threshold']==0,'S1 lifetime threshold must be zero')
    check('stage budgets',[s['parts_budget'] for s in stages]==[4,6,8,10,12,14],'stage budget progression 4/6/8/10/12/14 [S, §2.2]')
    check('pack capacities',[s['pack_capacity'] for s in stages]==[3,3,4,5,6,8] and all(s['frame_gate_required'] for s in stages if s['pack_capacity']>5),'pack capacity 3/3/4/5/6/8; >5 requires A186 gates (unmeasured)')
    mixes=[s['difficulty_mix'] for s in stages]+[data['late_army']['difficulty_mix']]
    check('difficulty sums',all(set(m)=={'easy','fair','hard','must_flee'} and sum(m.values())==100 and all(0<=v<=100 for v in m.values()) for m in mixes),'A194 intended difficulty percentages sum to 100 (win rates require combat tests)')
    expected=[[45,35,15,5],[45,35,15,5],[40,38,17,5],[30,40,22,8],[25,38,27,10],[20,35,35,10],[60,25,10,5]]
    check('difficulty profile',[[m[k] for k in ('easy','fair','hard','must_flee')] for m in mixes]==expected,'A194 / §2.2 intended mixes, including late army relief')
    active=[r for r in data['rows'] if r['minute']<=end]
    event_times={size:[] for size in ('small','medium','big')}
    novelty=[]; progress=[]
    for row in active:
        for e in row['events']:
            event_times[e['kind']].append(row['minute']); progress.append(row['minute'])
            if e['kind'] in ('medium','big'): novelty.append(row['minute'])
    gap_sets={kind:gaps(ts,end) for kind,ts in event_times.items()}
    gap_sets.update(progress=gaps(progress,end),medium_or_big=gaps(novelty,end))
    # Bigger rewards count as progress and as a medium-or-better beat, never vice versa.
    for name,key,limit in [('small gap','progress','small_gap_max_min'),('medium gap','medium_or_big','medium_gap_max_min'),('nothing-new gap','medium_or_big','nothing_new_gap_max_min'),('big gap','big','big_gap_max_min')]:
        worst=max(gap_sets[key]); check(name,worst<=rules[limit],f'{name}: {worst:g} min; maximum {rules[limit]:g} (opening and tail included)')
    valley_progress=max(gaps([t for t in progress if t<=20],min(end,20)))
    valley_medium=max(gaps([t for t in novelty if t<=20],min(end,20)))
    check('valley stimuli',valley_progress<=1.5,f'valley progress/stimulus gap: {valley_progress:g} min; maximum 1.5 (§4)')
    check('valley medium',valley_medium<=5,f'valley medium gap: {valley_medium:g} min; maximum 5 (§4)')
    first_hour=max(gaps([t for t in novelty if t<=60],min(end,60)))
    check('first hour cadence',first_hour<=6,f'first-hour medium-or-big gap: {first_hour:g} min; target maximum 6 (§1.4)')
    for label,lo,hi in [('Rondo first bond, signature, motif, recruitment',0,6),('Low step',0,15),('pass reveal',17,23)]:
        marks=[r['minute'] for r in active if any(e['label']==label for e in r['events'])]
        first=min(marks) if marks else None
        check(label,first is not None and lo<=first<=hi,f'{label}: {first} min; required {lo}–{hi} (GL-B2)')
    results={}
    for path in PATHS:
        total=balance=0; stage_index=0
        owned={p['id']:p['points'] for p in data['starter_parts']}
        worn=list(owned); motifs=set(); phrases=set(); understood=set(); discoveries=set()
        unlocks=[0]+[None]*5; ledger=[]; first_part=first_wear=None
        all_good_budget=True; all_good_balance=True; signatures=True; ownership=True; duplicate_content=True; reachable=True
        source_totals={}; reset_times=[]
        for row in active:
            t=row['minute']; gained=spent=0; breakdown={}; labels=[]; sizes=[]
            for e in row['events']:
                labels.append(e['label']); sizes.append(e['kind'])
                bundles=[(e.get('shared_sources',{}),e.get('tier','easy'))]
                if 'encounter' in e:
                    c=e['encounter']; bundles.append((c[path+'_sources'],c['tier']))
                    nominal=next(s for s in reversed(stages) if s['target_min']<=t)
                    reachable &= c['species'] in nominal['species_reachable']
                for sources,tier in bundles:
                    for source,count in sources.items():
                        amount=source_dna(data,{source:count},tier)
                        breakdown[source]=breakdown.get(source,0)+amount
                        source_totals[source]=source_totals.get(source,0)+amount
                        gained+=amount
                # Unlock from lifetime DNA, before this row's spending or nest swap.
                while stage_index<5 and total+gained>=stages[stage_index+1]['lifetime_dna_threshold']:
                    stage_index+=1; unlocks[stage_index]=t; reset_times.append(t)
                for key in ('parts_shared','parts_'+path):
                    for part in e.get(key,[]):
                        if part['id'] not in owned and first_part is None: first_part=t
                        owned[part['id']]=part['points']
                        if key=='parts_befriender' and 'encounter' in e:
                            signatures &= part['id']==e['encounter']['species']+'.signature'
                for key,collection in [('motif',motifs),('phrase',phrases),('understood',understood),('discovery',discoveries)]:
                    if key in e:
                        duplicate_content &= e[key] not in collection
                        collection.add(e[key])
                loadout=e.get('wear_'+path,e.get('wear'))
                if loadout is not None:
                    worn=loadout[:]
                    ownership &= all(p in owned for p in worn)
                    if first_wear is None and any(p not in {p['id'] for p in data['starter_parts']} for p in worn): first_wear=t
                cost=e.get('spend',0); spent+=cost
                all_good_balance &= balance+gained-spent>=0
            total+=gained; balance+=gained-spent
            stage=stages[stage_index]; points=sum(owned.get(p,0) for p in worn)
            all_good_budget &= points<=stage['parts_budget']
            nominal=next(s for s in reversed(stages) if s['target_min']<=t)
            ledger.append({'minute':t,'site':nominal['site'],'events':'; '.join(labels),'reward_sizes':','.join(sizes),
                           'dna_gained':gained,'dna_sources':json.dumps(breakdown,sort_keys=True),'dna_total':total,'balance':balance,'spent':spent,
                           'stage':stage['id'],'parts_owned':len(owned),'parts_library':','.join(sorted(owned)), 'parts_worn':','.join(worn),'points_used':points,'parts_budget':stage['parts_budget'],
                           'motifs':len(motifs),'phrases':len(phrases),'understood':len(understood),'pack_capacity':stage['pack_capacity'],
                           'new_verbs':'; '.join(stage['new_verbs']) if t in reset_times or t==0 else '',
                           'species_reachable':'; '.join(nominal['species_reachable']),
                           'difficulty_mix':json.dumps(data['late_army']['difficulty_mix'] if t>=data['late_army']['minute'] else nominal['difficulty_mix'],sort_keys=True)})
        check(path+' first part',first_part is not None and first_part<=rules['first_part_max_min'],f'{path} first part: {first_part} min; required ≤{rules["first_part_max_min"]:g}')
        check(path+' first wear',first_wear is not None and first_wear<=rules['first_wear_max_min'],f'{path} first worn part: {first_wear} min; required ≤6')
        check(path+' E1 window',unlocks[1] is not None and 10<=unlocks[1]<=13,f'{path} E1: {unlocks[1]} min; required 10–13 (GL-B2)')
        for stage,actual in zip(stages[1:],unlocks[1:]):
            target=stage['target_min']
            check(path+' '+stage['id'],actual is not None and abs(actual-target)<=target*rules['evolution_tolerance'],f'{path} {stage["id"]} unlock: {actual} min; target {target} ±15%')
        for name,value,detail in [('budget',all_good_budget,'worn points within unlocked stage budget'),('balance',all_good_balance,'balance never negative; spending does not reduce lifetime DNA'),('ownership',ownership,'every worn part is owned'),('signature',signatures,'befriend awards only species signature parts'),('novelty',duplicate_content,'no repeated motif, phrase, understood species or discovery counted as new')]:
            check(path+' '+name,value,f'{path}: {detail}')
        check(path+' reachability',reachable,f'{path}: encounter species reachable on nominal regional route')
        # Library targets describe stage entry; late S6 library is reported separately.
        for i,stage in enumerate(stages):
            t=unlocks[i]
            entry=next((r for r in ledger if r['minute']==t),None) if t is not None else None
            low,high=stage['parts_owned_target']
            count=entry['parts_owned'] if entry else None
            check(path+' library '+stage['id'],count is not None and low<=count<=high,f'{path} {stage["id"]} entry library: {count}; §2.2 target {low}–{high}')
        check(path+' ending',len(understood)>=30 and len(phrases)>=5,f'{path} ending: {len(understood)}/30 understood, {len(phrases)}/5 phrases; body stage is not a gate (A204)')
        results[path]={'total':total,'balance':balance,'unlocks':unlocks,'ledger':ledger,'sources':source_totals,'parts_owned':len(owned)}
    a,b=(results[p]['total'] for p in PATHS)
    parity=relative_gap(a,b)
    check('DNA parity',parity<=rules['dna_parity_tolerance'],f'DNA parity: hunter {a:g}, befriender {b:g}; difference / smaller = {parity:.1%}; maximum 15% (A205)')
    for i,stage in enumerate(stages[1:],1):
        a,b=(results[p]['unlocks'][i] for p in PATHS)
        delta=relative_gap(a,b) if a is not None and b is not None else math.inf
        check('stage parity '+stage['id'],delta<=rules['stage_parity_tolerance'],f'{stage["id"]} stage-time parity: {a} vs {b} min; {delta:.1%} difference / earlier; maximum 10% (§1.2 / GL-B3)')
    # DNA/min inputs are audit labels, never an extra income source.
    for i,stage in enumerate(stages):
        stop=stages[i+1]['target_min'] if i<5 else end
        for path in PATHS:
            gained=sum(r['dna_gained'] for r in results[path]['ledger'] if stage['target_min']<r['minute']<=stop)
            observed=gained/(stop-stage['target_min']) if stop>stage['target_min'] else 0
            declared=stage['dna_per_min_assumption'][path]
            check(path+' rate '+stage['id'],abs(observed-declared)<1e-5,f'{path} {stage["id"]} DNA/min assumption {declared:g}; ledger {observed:.6f}')
    return {'checks':checks,'paths':results,'gaps':gap_sets,'event_times':event_times}


def calibration_tables(data, result):
    """Historical evidence only; never used to evaluate the curve."""
    if 'calibration' not in data:
        return []
    before=data['calibration']['before']
    lines=['## Before / after — A206', '', data['calibration']['decision'], '',
           f'Rule breaks: **{before["failures"]} → {sum(not c["passed"] for c in result["checks"])}**. Part arrivals, encounter counts, opening milestones and acceptance tolerances are unchanged.', '',
           '| Stage | Target min | Threshold before → after | Unlock H / B before → after | Entry library H / B before → after | Library target |',
           '|---|---:|---|---|---|---|']
    for i,s in enumerate(data['stages']):
        old_unlock=' / '.join(str(before['paths'][p]['unlocks'][i]) for p in PATHS)
        new_unlock=' / '.join(str(result['paths'][p]['unlocks'][i]) for p in PATHS)
        old_library=' / '.join(str(before['paths'][p]['entry_libraries'][i]) for p in PATHS)
        new_library=' / '.join(str(next(r['parts_owned'] for r in result['paths'][p]['ledger'] if r['minute']==result['paths'][p]['unlocks'][i])) for p in PATHS)
        lines.append(f'| {s["id"]} | {s["target_min"]} | {before["thresholds"][i]} → {s["lifetime_dna_threshold"]} | {old_unlock} → {new_unlock} | {old_library} → {new_library} | {s["parts_owned_target"][0]}–{s["parts_owned_target"][1]} |')
    lines += ['', '| Path | Lifetime DNA before | Lifetime DNA after |', '|---|---:|---:|']
    for p in PATHS:
        lines.append(f'| {p} | {before["paths"][p]["total"]} | {result["paths"][p]["total"]} |')
    lines += ['', '### Per-source DNA: starting values for the C table', '',
              '| Source | Before | Final [S] | Scaling |', '|---|---:|---:|---|']
    for source,value in data['dna_sources'].items():
        scaling='× tier (1 / 2 / 3 / 5)' if source in data['source_rules']['tiered'] else 'flat'
        lines.append(f'| {source} | {before["dna_sources"][source]} | {value} | {scaling} |')
    lines += ['', 'A206 starting choice: kill + carcass rises from 9 to 18 × tier; bond + recruit falls from 28 to 18 × tier, near their 18.5 midpoint with integer rewards. Both individual hunting rewards rise and both social rewards fall. Total-DNA parity improves from 93.4% to 0%; S3–S6 stage-time parity improves from 56.1%/68.5%/86.0%/83.2% to 0%. Thresholds fit the new common income; later social entry now has time to accumulate the existing parts. No extra part grants are needed.', '']
    return lines


def report(data, result):
    failed=sum(not c['passed'] for c in result['checks'])
    lines=['# GL-0 paper growth curve','',f'**{failed} rule breaks; {len(result["checks"])-failed} checks pass. Owner tracker confirmation pending.**','',
           '474 min / 7.9 h main path is an authored hypothesis, not a measured playthrough. All unlabeled numbers below are starting values [S] for GL-B1/B2/B3 and owner validation.',
           '', 'Inputs: [growth-curve.json](../../plans/growth-curve.json). Sources: [growth-loop §§1–5](../../plans/growth-loop.md), [DESIGN A194/A205/A206](../../DESIGN.md) (A206 read from main).',
           '', 'Run: `python3 tools/growth/curve.py` (0 pass, 1 rule breaks, 2 invalid input). No third-party dependencies.',
           '', '## Body curve','', '| Stage | Target min | Lifetime threshold [S] | Original plan threshold | Hunter unlock | Befriender unlock | Budget | Library target at entry | Pack capacity | DNA/min H / B [S] |',
           '|---|---:|---:|---:|---:|---:|---:|---|---:|---|']
    for i,s in enumerate(data['stages']):
        lines.append(f'| {s["id"]} {s["name"]} | {s["target_min"]} | {s["lifetime_dna_threshold"]} | {s["plan_threshold"]} | {result["paths"]["hunter"]["unlocks"][i]} | {result["paths"]["befriender"]["unlocks"][i]} | {s["parts_budget"]} | {s["parts_owned_target"][0]}–{s["parts_owned_target"][1]} | {s["pack_capacity"]} | {s["dna_per_min_assumption"]["hunter"]:.2f} / {s["dna_per_min_assumption"]["befriender"]:.2f} |')
    lines += [''] + calibration_tables(data,result)
    lines += ['', 'Thresholds fit the common hunter/befriender ledger at the five target marks; they replace, rather than silently retain, §2.2’s unmeasured threshold guesses. Unlock is the earliest threshold crossing, with an available nest assumed. DNA/min is derived over each nominal stage interval, not added again as income. Spending uses balance only; part swaps do not evolve or reset companions. Every stage-up resets actual companions to 3; capacity is a separate proposed ceiling.', '', '## Verbs, reach and difficulty','', '| Stage | New verbs | Cumulative reachable species (nominal route) | Intended easy/fair/hard/flee |','|---|---|---|---|']
    for s in data['stages']:
        lines.append(f'| {s["id"]} | {"; ".join(s["new_verbs"])} | {"; ".join(s["species_reachable"])} | {"/".join(str(s["difficulty_mix"][k]) for k in ("easy","fair","hard","must_flee"))} |')
    lines += ['',f'Late army relief begins at minute {data["late_army"]["minute"]} [S]: 60/25/10/5. These are intended scenario proportions, not measured win rates or the distribution of the 20 selected successful encounters. A194 needs the fight matrix; pack capacities above 5 need A186 performance/readability evidence.', '', '## DNA sources and parity','', '| Path | Lifetime DNA | Balance after purchases | Final parts owned | Source totals |','|---|---:|---:|---:|---|']
    for path in PATHS:
        r=result['paths'][path]
        lines.append(f'| {path} | {r["total"]} | {r["balance"]} | {r["parts_owned"]} | '+', '.join(f'{k}={v}' for k,v in sorted(r['sources'].items()))+' |')
    lines += ['', 'Same encounters, same tier, same shared exploration and fixed prologue. Hunter chooses kill + carcass; befriender chooses bond + recruit. The fixed prologue includes both a kill and a bond on both paths. Sources are explicit counts × base reward × tier (only kill/carcass/bond/recruit scale). New facts and sightings are one-time shared rewards. Repeat calls after fact 150 grant no DNA.', '', 'A206 balances explicit source rewards at 18×tier for either encounter path; no hidden balancing grant is applied. Recruitment frequency and action duration still need GL-B3 measurement. First-bond signatures are symbolic and species-specific; kill-table parts are symbolic separate allocations.', '', '## Reward schedule and gaps','', 'Gap histograms include time from start to first event and last event to finish. Simultaneous events count once. Medium-or-big defines “something new”; DNA-only pops cannot conceal a novelty drought. Small-progress cadence includes every reward size. Exclusive size histograms are shown separately.', '', '| Stream | Events (unique minutes) | Max gap min | Gap histogram min: count |','|---|---:|---:|---|']
    for key,values in result['gaps'].items():
        hist={}
        for v in values:
            label='≤2' if v<=2 else '2–3' if v<=3 else '3–6' if v<=6 else '6–10' if v<=10 else '10–30' if v<=30 else '30–60' if v<=60 else '>60'
            hist[label]=hist.get(label,0)+1
        count=len(set(result['event_times'].get(key,[]))) if key in result['event_times'] else len(values)-1
        lines.append(f'| {key} | {count} | {max(values):g} | '+', '.join(f'{k}: {v}' for k,v in hist.items())+' |')
    lines += ['', 'Small stimuli every 2 min; medium finds every 4 min through hour one, then every 8 min, with extra encounter rewards. Big beats are authored between stage-ups to avoid 85–105 min body-stage stretches becoming empty. First part 2:30; first wear 5:30; first bond 5:00; Low step 13:00; pass reveal 20:00.', '', 'Plan inconsistency resolved as a starting schedule choice: §3.3 puts Hail at 330 min in S6, but S6 begins at 345. This curve puts Hail at 350 min, after S6. Species and clues allocated beyond §2.2 are provisional, not canon approval.', '', '## Every rule check','']
    lines += [f'- **{"PASS" if c["passed"] else "FAIL"}** {c["detail"]}' for c in result['checks']]
    lines += ['', '## Evidence and limits','', '[DNA / stage / reward chart](curve.svg) · [Full per-minute, per-path ledger](ledger.csv). Ledger includes site, encounter, reward size, DNA by source, total, balance, owned/worn parts, points, motifs, phrases, understood count, stage, capacity, verbs, reachable species and intended difficulty.','']
    lines += ['- '+x for x in data['provenance']['limitations']]
    lines += ['', 'Original threshold guesses, difficulty win probabilities, tier skill gaps, successful escapes, map stimulus spacing, actual travel, combat/bond durations, drop RNG, usable organs, voice/pack/phrase dependencies, and frame checks require the game or owner. A paper schedule cannot certify these. No ending gate on body stage is introduced.','']
    return '\n'.join(lines)


def svg(data, result):
    tables=[line for paragraph in calibration_tables(data,result) for line in (textwrap.wrap(paragraph.lstrip('# '),width=165) or [''])]
    width,height=1200,650+len(tables)*22; left,right,top,bottom=80,35,65,155
    plot_w=width-left-right; plot_h=height-top-bottom
    ymax=max(1,max(r['total'] for r in result['paths'].values()))*1.1
    x=lambda t:left+t/data['duration_min']*plot_w
    y=lambda v:top+plot_h-v/ymax*plot_h
    out=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" role="img" aria-labelledby="title desc">', '<title id="title">GL-0 lifetime DNA over 474 minutes</title>', '<desc id="desc">Hunter and befriender DNA, stage unlock markers and reward event strips. Unmeasured paper assumptions; A206 before/after tables and starting DNA values below; full checks in curve.md.</desc>', '<rect width="100%" height="100%" fill="#fff"/>', '<g font-family="sans-serif" font-size="13" fill="#202b33">', '<text x="80" y="27" font-size="20">GL-0 · lifetime DNA · paper assumptions [S]</text>']
    for tick in range(0,481,60):
        if tick>data['duration_min']: continue
        out += [f'<path d="M{x(tick):.1f} {top}V{top+plot_h}" stroke="#e1e6e9"/>',f'<text x="{x(tick):.1f}" y="{top+plot_h+23}" text-anchor="middle">{tick}</text>']
    for i in range(6):
        value=ymax*i/5
        out += [f'<path d="M{left} {y(value):.1f}H{width-right}" stroke="#e1e6e9"/>',f'<text x="{left-10}" y="{y(value)+4:.1f}" text-anchor="end">{value:.0f}</text>']
    for path,color in [('hunter','#236b9c'),('befriender','#b65319')]:
        r=result['paths'][path]; coords=[f'{x(0):.1f},{y(0):.1f}']
        previous=0
        for row in r['ledger']:
            coords += [f'{x(row["minute"]):.1f},{y(previous):.1f}',f'{x(row["minute"]):.1f},{y(row["dna_total"]):.1f}']; previous=row['dna_total']
        out.append(f'<polyline points="{" ".join(coords)}" fill="none" stroke="{color}" stroke-width="2.5"/>')
        for i,t in enumerate(r['unlocks'][1:],1):
            if t is None: continue
            threshold=data['stages'][i]['lifetime_dna_threshold']
            out.append(f'<circle cx="{x(t):.1f}" cy="{y(threshold):.1f}" r="5" fill="{color}"><title>{path} S{i+1}: {t:g} min; DNA {threshold}</title></circle>')
            out.append(f'<text x="{x(t)+7:.1f}" y="{y(threshold)+(18 if path=="hunter" else -9):.1f}" fill="{color}">S{i+1}</text>')
    out += ['<text x="600" y="542" text-anchor="middle">Elapsed minutes (474 min = 7.9 h)</text>','<text x="83" y="50" fill="#236b9c">Hunter</text>','<text x="170" y="50" fill="#b65319">Befriender</text>','<text x="290" y="50">Dots = actual lifetime-threshold unlocks (nest access assumed)</text>']
    for i,(size,color) in enumerate([('small','#788c95'),('medium','#326f74'),('big','#7d426d')]):
        yy=570+i*24
        out.append(f'<text x="{left-10}" y="{yy+4}" text-anchor="end">{size}</text>')
        for t in sorted(set(result['event_times'][size])):
            out.append(f'<path d="M{x(t):.1f} {yy-6}v12" stroke="{color}" stroke-width="2"><title>{size} reward: {t:g} min</title></path>')
    for i,line in enumerate(tables):
        out.append(f'<text x="30" y="{675+i*22}" font-family="monospace" font-size="11">{escape(line)}</text>')
    out += ['</g></svg>']
    return '\n'.join(out)+'\n'


def main(argv=None):
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data',type=Path,default=ROOT/'docs/plans/growth-curve.json')
    parser.add_argument('--output-dir',type=Path,default=ROOT/'docs/evidence/growth')
    args=parser.parse_args(argv)
    try:
        data=json.loads(args.data.read_text()); result=evaluate(data)
    except (OSError,ValueError,KeyError,TypeError,IndexError,ZeroDivisionError) as exc:
        print(f'Invalid curve: {exc}',file=sys.stderr); return 2
    content=report(data,result)
    args.output_dir.mkdir(parents=True,exist_ok=True)
    (args.output_dir/'curve.md').write_text(content)
    (args.output_dir/'curve.svg').write_text(svg(data,result))
    with (args.output_dir/'ledger.csv').open('w',newline='') as stream:
        fields=['path']+list(result['paths']['hunter']['ledger'][0])
        writer=csv.DictWriter(stream,fieldnames=fields,lineterminator="\n"); writer.writeheader()
        for path in PATHS:
            for row in result['paths'][path]['ledger']: writer.writerow({'path':path,**row})
    print(content)
    return int(any(not c['passed'] for c in result['checks']))


if __name__=='__main__':
    sys.exit(main())
