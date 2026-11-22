"""Offline exoplanet derivation contract and physics checks (L-EXO40).

Tolerances: 5% gravity/scale height/Jeans and 2 K boiling (rounding and
saturation-curve rounding); 15% Teq for heterogeneous archive albedo
conventions. Teq uses full redistribution, Bond albedo 0 unless stated.
These are validator tolerances, not gameplay values.
"""
import math
from collections import Counter

CHAIN_KEYS = ('biochemistry', 'energy_source', 'solvent_temperature', 'gravity_pressure',
              'light', 'day_locking', 'oxygen_oxidisers', 'hazards')
CONFIDENCES = ('measured', 'derived', 'estimated', 'speculative')
FRAME = """
EXOPLANET: follow lore/rules/derivation.md. Derive FORWARD from the immutable
real block. Fill only nulls, with a method and confidence. biochem_hint is a
candidate, never a fact: water is not the default. Derive solvent and backbone
from temperature, pressure and available elements, explain silicon vs carbon.
First write and audit the derivation sheet, then the BIOSPHERE (producers,
energy budget, food web), then creatures. Say 'probably lifeless' honestly;
extremophiles, future life and exotic chemistry must be marked speculative.
Every creature trait needs a structured because: <derivation key>. Biosphere
before characters; at most one named violation of known physics per world.
Oxygen gates per lore/rules/technosphere.md: flame >=16% outside water,
dry wildfire >=18%, wet wildfire >25%, open fire/metallurgy >=18%.
These thresholds are starting values, not measured laws. State pressure and
pO2, fuel moisture, alternative heat paths and uncertainty near thresholds.
"""
CONTRACT = """
Output ONLY a cpore.derivation/1 JSON object:
{"schema":"cpore.derivation/1", "world": WORLD_ID, "real": EXACT_REAL_BLOCK,
 "chain": [{"key": KEY, "value": value, "formula_or_source": source or formula,
            "inputs": ["real.FIELD", ...], "confidence": "measured|derived|estimated|speculative"}],
 "quantities": {KEY: {"value": number or object, "formula_or_source": str,
                       "inputs": {INPUT: number}, "confidence": CONFIDENCE}},
 "violation": {"what": str, "why": str, "where_it_shows_in_play": str} (optional)}
chain keys MUST be in this exact order: biochemistry, energy_source,
solvent_temperature, gravity_pressure, light, day_locking, oxygen_oxidisers, hazards.
biochemistry.value is {"class": one of water_carbon, silicon_hot, silicon_cold,
ammonia_carbon, sulfuric_acid_carbon, supercritical_fluid, liquid_sulfur,
probably_lifeless, "reason": str}. Every chain item needs all four fields.
Unknowns are null with an explicit explanation, never invented measurements.
quantities records every numeric physical claim used in the chain. Supported
checks (SI unless named): gravity_g inputs mass_earth, radius_earth;
teq_k inputs star_luminosity_lsun, semi_major_axis_au, albedo (default 0), redistribution_factor (1 full, 2 dayside, 4 substellar; default 1);
scale_height_m inputs temperature_k, molar_mass_g_mol, gravity_g;
water_boiling_k inputs pressure_bar (triple point through critical point);
jeans_parameter inputs temperature_k (EXOBASE, not surface), molecular_mass_u,
mass_earth, radius_earth (EXOBASE radius in Earth radii).
Always include gravity_g and teq_k when computable. Include scale_height_m,
water_boiling_k and jeans_parameter whenever the chain uses those arguments.
Include oxygen with value {o2_pct:number, pressure_bar:number, po2_bar:number,
underwater:bool, flame:bool, wildfire:bool, wet_wildfire:bool, open_fire:bool},
inputs citing the atmosphere assumptions. If unknown use value:null and explain.
In the chain cite quantities as quantities.KEY; real.FIELD must name a real
field. Do not present an upper limit or m sin i as an exact measurement.
"""


def _number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def _matches(actual, expected, confidence='', tolerance=.05, absolute=.005):
    if _number(expected) and not _number(actual): return False
    if not (_number(actual) and _number(expected)):
        return actual == expected
    margin = max(absolute, abs(expected) * tolerance)
    if confidence == 'upper_limit':
        return actual <= expected + margin
    if confidence in ('measured_minimum', 'lower_limit'):
        return actual >= expected - margin
    return abs(actual - expected) <= margin


def calculate(key, inputs):
    """No eval: only explicit dimensional formulas; invalid domains fail closed."""
    def positive(k):
        v = inputs[k]
        if not _number(v) or v <= 0:
            raise ValueError(f'{k} must be positive')
        return v
    if key == 'gravity_g':
        return positive('mass_earth') / positive('radius_earth') ** 2
    if key == 'teq_k':
        a = inputs.get('albedo', 0)
        if not _number(a) or not 0 <= a < 1:
            raise ValueError('albedo must be in [0, 1)')
        f = inputs.get('redistribution_factor', 1)
        if not _number(f) or not 1 <= f <= 4: raise ValueError('redistribution_factor must be in [1, 4]')
        # Stefan-Boltzmann radiative balance; Lsun, AU, sigma -> 278.3 K.
        return 278.3 * (positive('star_luminosity_lsun') * (1-a) * f) ** .25 / math.sqrt(positive('semi_major_axis_au'))
    if key == 'scale_height_m':
        # Ideal gas hydrostatic H = R T / (mu g); CODATA R, standard gravity.
        return 8.314462618 * positive('temperature_k') / (positive('molar_mass_g_mol') / 1000 * 9.80665 * positive('gravity_g'))
    if key == 'water_boiling_k':
        # IAPWS saturation-pressure correlation (1992 release), water critical
        # point 647.096 K / 22.064 MPa; invert monotonically, no steam-table API.
        p = positive('pressure_bar')
        if not .00611657 <= p <= 220.64:
            raise ValueError('water saturation requires 0.00611657–220.64 bar (triple to critical point)')
        lo, hi = 273.16, 647.096
        for _ in range(70):
            t = (lo + hi) / 2
            tau = 1 - t/647.096
            terms = zip((-7.85951783, 1.84408259, -11.7866497, 22.6807411, -15.9618719, 1.80122502),
                        (1, 1.5, 3, 3.5, 4, 7.5))
            pressure = 220.64 * math.exp(647.096/t * sum(c*tau**power for c, power in terms))
            if pressure < p: lo = t
            else: hi = t
        return (lo + hi) / 2
    if key == 'jeans_parameter':
        # lambda = GMm/(kTr); Earth GM/r = g0 Rearth; CODATA u/k.
        return (9.80665 * 6371000 * positive('mass_earth') / positive('radius_earth') *
                positive('molecular_mass_u') * 1.66053906660e-27 / (1.380649e-23 * positive('temperature_k')))
    raise ValueError(f'unsupported quantity {key}')


def declared_violations(obj):
    found = []
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k == 'violation' and v is not None:
                found.extend(v if isinstance(v, list) else [v])
            else: found.extend(declared_violations(v))
    elif isinstance(obj, list):
        for v in obj: found.extend(declared_violations(v))
    return found


def validate_sheet(sheet, real):
    errors = []
    if not isinstance(real, dict): return ["real block must be an object"]
    if not isinstance(sheet, dict):
        return ['derivation must be an object']
    if sheet.get('schema') != 'cpore.derivation/1': errors.append('invalid derivation schema')
    if sheet.get('real') != real: errors.append('derivation real block contradicts fixed measurements')
    chain = sheet.get('chain', [])
    if not isinstance(chain, list) or [x.get('key') if isinstance(x, dict) else None for x in chain] != list(CHAIN_KEYS):
        errors.append('derivation chain keys missing or out of order'); chain = []
    quantities = sheet.get('quantities', {})
    if not isinstance(quantities, dict): errors.append('quantities must be an object'); quantities = {}
    keys = set(CHAIN_KEYS) | set(quantities)
    def item_check(item, key):
        if not isinstance(item, dict): errors.append(f'{key}: item must be an object'); return False
        for field in ('value', 'formula_or_source', 'inputs', 'confidence'):
            if field not in item: errors.append(f'{key}: missing {field}')
        if item.get('confidence') not in CONFIDENCES: errors.append(f'{key}: invalid confidence')
        if not isinstance(item.get('formula_or_source'), str) or not item['formula_or_source'].strip(): errors.append(f'{key}: missing formula or source')
        inputs = item.get('inputs')
        if not isinstance(inputs, (dict, list)) or not inputs: errors.append(f'{key}: inputs must be nonempty')
        if isinstance(inputs, list):
            for link in inputs:
                if not isinstance(link, str) or not (link in keys or link.startswith('real.') and link[5:] in real or link.startswith('quantities.') and link[11:] in quantities):
                    errors.append(f'{key}: unknown input {link}')
        return True
    for item in chain: item_check(item, item['key'])
    bio = chain[0].get('value') if chain else None
    if not isinstance(bio, dict) or bio.get('class') not in ('water_carbon', 'silicon_hot', 'silicon_cold', 'ammonia_carbon', 'sulfuric_acid_carbon', 'supercritical_fluid', 'liquid_sulfur', 'probably_lifeless'): errors.append('biochemistry needs a derived class')
    violations = declared_violations(sheet)
    if len(violations) > 1: errors.append('more than one violation')
    for v in violations:
        if not isinstance(v, dict) or not all(isinstance(v.get(k), str) and v[k].strip() for k in ('what', 'why', 'where_it_shows_in_play')):
            errors.append('violation needs what, why, where_it_shows_in_play')
    for key in ('gravity_g', 'teq_k'):
        needed = ('mass_earth', 'radius_earth') if key == 'gravity_g' else ('star_luminosity_lsun', 'semi_major_axis_au')
        computable = all(_number(real.get(k)) and real[k] > 0 for k in needed)
        if computable and (not isinstance(quantities.get(key), dict) or quantities[key].get('value') is None):
            errors.append(f'{key}: computable quantity is required')
        if computable and _number(real.get(key)):
            assumptions = quantities.get(key, {}).get('inputs', {}) if isinstance(quantities.get(key), dict) else {}
            thermal = {k: assumptions[k] for k in ('albedo', 'redistribution_factor') if isinstance(assumptions, dict) and k in assumptions} if key == 'teq_k' else {}
            try: expected = calculate(key, {**real, **thermal})
            except (ValueError, TypeError): expected = calculate(key, real)
            confidence = real.get('confidence', {}).get(key, '')
            # A derived gravity inherits bounds on M and inverse R².
            if key == 'gravity_g' and not confidence.endswith('limit') and confidence != 'measured_minimum':
                mc, rc = (real.get('confidence', {}).get(k) for k in needed)
                if mc == 'upper_limit' or rc == 'measured_minimum': confidence = 'upper_limit'
                elif mc == 'measured_minimum' or rc == 'upper_limit': confidence = 'measured_minimum'
            # real[key] is the bound; calculated value must satisfy that bound.
            if not _matches(expected, real[key], confidence, .15 if key == 'teq_k' else .05):
                errors.append(f'real.{key}: contradicts recomputed value {expected:.5g}')
    for key, item in quantities.items():
        if not item_check(item, key): continue
        value, inputs = item.get('value'), item.get('inputs')
        if value is None: continue  # Explicitly unknown; explanation required above.
        if key == 'oxygen':
            try:
                pct, pressure = value['o2_pct'], value['pressure_bar']
                if not isinstance(value['underwater'], bool): raise ValueError('underwater must be boolean')
                if not _number(pct) or not 0 <= pct <= 100 or not _number(pressure) or pressure <= 0: raise ValueError('invalid oxygen or pressure')
                if not _matches(value['po2_bar'], pct/100*pressure): errors.append('oxygen: incorrect po2_bar')
                for field, expected in dict(flame=pct >= 16 and not value['underwater'], wildfire=pct >= 18 and not value['underwater'], wet_wildfire=pct > 25 and not value['underwater'], open_fire=pct >= 18 and not value['underwater']).items():
                    if not isinstance(value[field], bool) or value[field] != expected: errors.append(f'oxygen: {field} contradicts D-28 threshold')
            except (KeyError, TypeError, ValueError) as e: errors.append(f'oxygen: {e}')
            continue
        try:
            if not isinstance(inputs, dict): raise ValueError('numeric quantity needs named numeric inputs')
            # Inputs that repeat fixed measurements may not quietly change them.
            for k, v in inputs.items():
                if real.get(k) is not None and not _matches(v, real[k], real.get('confidence', {}).get(k, '')):
                    raise ValueError(f'input {k} contradicts real block')
            expected = calculate(key, inputs)
            if not _number(value) or not _matches(value, expected, tolerance=.15 if key == 'teq_k' else .05, absolute=2 if key == 'water_boiling_k' else .005):
                errors.append(f'{key}: contradicts recomputed value {expected:.5g}')
            if real.get(key) is not None and not _matches(value, real[key], real.get('confidence', {}).get(key, ''), .15 if key == 'teq_k' else .05):
                errors.append(f'{key}: contradicts real block')
        except (KeyError, TypeError, ValueError, OverflowError) as e: errors.append(f'{key}: {e}')
    return errors


def validate_traits(creature, sheet):
    keys = {i['key'] for i in sheet.get('chain', []) if isinstance(i, dict) and 'key' in i} | set(sheet.get('quantities', {}))
    return [f'chains[{i}]: trait needs because: <derivation key> (unknown or missing {ch.get("because")!r})'
            for i, ch in enumerate(creature.get('chains', [])) if not isinstance(ch.get('because'), str) or ch['because'] not in keys]


def quota_report(seeds, sheets):
    worlds = [w for w in seeds if w.get('kind') == 'exoplanet']
    def summary(classes):
        counts = Counter(c for c in classes if c)
        n = len(worlds); water = counts['water_carbon']; silicon = sum(v for k, v in counts.items() if k.startswith('silicon_'))
        return dict(counts=dict(sorted(counts.items())), total=n, present=sum(counts.values()),
                    complete=sum(counts.values()) == n, water_carbon=water, silicon=silicon,
                    passes=(bool(n) and water <= n*.4 and silicon >= n*.2 and counts['silicon_hot'] > 0 and counts['silicon_cold'] > 0) if sum(counts.values()) == n else None)
    derived = {}
    for wid, s in sheets.items():
        for item in s.get('chain', []):
            if item.get('key') == 'biochemistry' and isinstance(item.get('value'), dict): derived[wid] = item['value'].get('class')
    result = dict(hint=summary([w.get('biochem_hint', {}).get('class') for w in worlds]),
                  derived=summary([derived.get(w['id']) for w in worlds]))
    batches = {str(w.get('batch', 'unassigned')) for w in worlds}
    if len(batches) > 1:
        result['by_batch'] = {batch: quota_report([w for w in worlds if str(w.get('batch', 'unassigned')) == batch], sheets) for batch in sorted(batches)}
    return result


def validate_facts(world, sheet):
    """Facts use explicit keys; do not try to infer numbers out of prose."""
    errors = []
    if len(declared_violations(world)) + len(declared_violations(sheet)) > 1:
        errors.append('more than one violation across world and derivation')
    real = world.get('real', {})
    quantities = sheet.get('quantities', {})
    keys = set(quantities) | set(CHAIN_KEYS) | {'real.' + k for k in real}
    for fact in world.get('facts', []):
        key = fact.get('provenance', {}).get('derivation_key')
        fid = fact.get('id')
        if not isinstance(key, str) or key not in keys:
            errors.append(f'{fid}: missing or invalid derivation_key'); continue
        if 'value' not in fact: continue
        value = fact['value']
        if key.startswith('real.'):
            field = key[5:]
            if real[field] is not None and not _matches(value, real[field], real.get('confidence', {}).get(field, '')):
                errors.append(f'{fid}: contradicts real.{field}')
        elif key in quantities:
            expected = quantities[key].get('value')
            if not _matches(value, expected): errors.append(f'{fid}: contradicts derivation quantity {key}')
        elif _number(value): errors.append(f'{fid}: numeric fact needs a quantity or real.FIELD key')
    return errors
