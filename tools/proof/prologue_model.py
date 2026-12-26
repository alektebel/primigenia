#!/usr/bin/env python3
"""EV-1: the first chain of tasks ("First loop", godot/game/data/quests/first.json) as a small abstract model, explored in full.

What this is: a finite-state abstraction of exactly the facts the five task conditions read (godot/game/stage/quest.gd `holds` and
`_remember`) and the events of the C core that change them (core/src/stage_nest.c raid_step / nest_break / grazer_*, stage_social.c
check_bond, stage_world.c RECRUIT, stage_parts.c parts_death, stage_genome.c cp_stage_edit). Python 3 standard library only.

What this is NOT: a proof about the C code. The proof is about this model. tests/test_prologue_tie.c drives the real core through each
transition and prints the real before/after in the model's own vocabulary; `make proof` feeds those lines back through this file
(`--check-tie`), so a transition whose real effect differs from the model's fails the run. Transitions the real checks do not cover are
listed in docs/briefs/prologue-proof-result.md.

Run:  python3 tools/proof/prologue_model.py                 explore, prove, print
      python3 tools/proof/prologue_model.py --bug=egg-in-mound   the old egg rule: must FAIL with the shortest path
      python3 tools/proof/prologue_model.py --bug=leader|ritual|walk-in   one old herd rule (A243.1) back on, herd harmed: each must FAIL
      python3 tools/proof/prologue_model.py --check-tie FILE      compare the real core's before/after lines with the model
"""
import os, re, sys
from collections import deque, namedtuple

# ---- parameters (starting values read back from the real core by tests/test_prologue_tie.c, which asserts they are equal) ----------

EGGS0 = 3          # stage_parts.c parts_reset: p->eggs=3
def _core_need():
    """The first-growth DNA need, read from the core's one home (CP_STAGE_FIRST_GROWTH_DNA in core/include/cpore/world.h), never copied."""
    h = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "core", "include", "cpore", "world.h")
    m = re.search(r"#define\s+CP_STAGE_FIRST_GROWTH_DNA\s+(\d+)", open(h).read())
    if not m:
        raise SystemExit("CP_STAGE_FIRST_GROWTH_DNA not found in world.h")
    return int(m.group(1))


NEED = _core_need()   # stage_genome.c cp_stage_edit: dna_total < this refuses the first evolve (60 since A242.11)
PUA_COST = 8       # stage_parts.c CP_STAGE_PARTS "pua"
BOND_DNA = 6       # stage_social.c encounter_reward(i,8,6)=6*opening_tier; a grazer is tier 1 (only raiders have tiers 1-3 by radius)
ALLY_DNA = 12      # stage_social.c cp_stage_social_recruit_reward 12*opening_tier
NEST_DNA = 25      # stage_nest.c nest_break dna(25)
QUEST_DNA = (10, 10, 5, 20, 25)   # first.json rewards, paid by first_quest.gd _complete -> verb QUEST -> cp_stage_quest_award
EXTRA_UNITS = 9    # kills of the five raiders pay 12+12+24+24+36 = 108 = 9 units; a LOWER bound on the real pool (Zanco, Garfio, carcasses, finds come on top)
UNIT = 12
GRAZERS = 4        # stage_setup.gd add_first_loop: leader + 3 others
SCOUTS = 2         # two scouts of radius 42 cm
SIBS = 3           # stage_setup.gd setup.family
PACK_MAX = 3       # world.h CP_PACK_MAX
RITUAL_MAX = 2     # stage_nest.c grazer_step: the call is offered while fewer than 2 LIVING friends (A243.1, starting value; was `ever bonded<2`)
HERD = GRAZERS     # A243.1: a new grazer walks in only while the herd is under its starting size (4 members)
CAP = 255
NEED_CAP = [NEED]   # set by main() when --need is given (the cap must be the largest need that is checked)

TASKS = ("egg_back", "friend", "recruit", "nest", "evolve")
ALL_DONE = (1 << len(TASKS)) - 1
# egg location (the one egg the first raid takes)
HOMEEGG, SCOUT, MOUND, GROUND = 0, 1, 2, 3
# raid_kind (stage_nest.c enum CP_RAID_*)
WAIT, HOME, RETURN, DONE, GRAZER = 0, 1, 2, 3, 4
RNAME = ("wait", "home", "return", "done", "grazer-sortie")
LNAME = ("with the player", "on the scout", "in the mound", "on the ground")

# gl: a living leader (A243.1: when the leader dies the herd passes the lead to a living unbonded member); gu: living, never bonded, not the leader;
# gx: living, not bonded, bonded once before (its bond was broken by an attack: it can be befriended again, pays no bond DNA); ever: distinct grazers
# ever bonded (counted by the OLD ritual rule only; always 0 under the rules of this branch); gb/gp: living friends outside/inside the pack; gn: of gb, those never recruited.
F = ("eggs", "raid", "scouts", "sin", "egg", "mound", "flag", "gl", "gu", "gx", "ever", "gb", "gn", "gp", "sp", "so", "tot", "bal", "extra",
     "evolved", "done", "lost")
S = namedtuple("S", F)

# A263.2: the prologue opens on the chase: one egg is already on the scout, on its way to the mound (the real core's own opening is compared with this: TIESTART)
START = S(eggs=EGGS0 - 1, raid=RETURN, scouts=SCOUTS, sin=1, egg=SCOUT, mound=0, flag=0, gl=1, gu=GRAZERS - 1, gx=0, ever=0, gb=0, gn=0, gp=0,
          sp=SIBS, so=0, tot=0, bal=0, extra=EXTRA_UNITS, evolved=0, done=0, lost=0)


class Rules:
    """The switches. Default = the code of this branch (alpha-fix-quest). bug = the rule before the fix."""
    def __init__(self, bug=False, need=NEED, harm=True, spend=True, old_leader=False, old_ritual=False, old_walkin=False):
        self.harm = harm            # False: the herd is never harmed (no grazer dies, no friend is lost)
        self.spend = spend          # False: the player never spends the DNA in the shop (it is a harm to the DNA, not to the herd)
        self.bug = bug              # a scout that dies carrying the egg leaves it in the mound; a broken mound does not end the task
        self.need = need
        # the three OLD herd rules, one switch each (A243.1): the model must fail with any of them on
        self.old_leader = old_leader    # the leader's death is final: no other grazer takes the lead
        self.old_ritual = old_ritual    # only two grazers can ever bond (`ever bonded < 2`), a broken bond cannot be made again
        self.old_walkin = old_walkin    # no grazer walks in


def room(s):
    return s.sp + s.gp < PACK_MAX


def resolved(s):
    """stage_nest.c opening_raid_resolved: the herd accepts an approach only after the scout sortie has resolved."""
    return s.mound == 1 or (s.raid in (DONE, GRAZER) and s.egg != GROUND)


def cap(v):
    return min(v, CAP)


def gain(s, amount):
    # tot only matters against NEED, bal only against PUA_COST: both are capped there, which keeps the state space small
    return dict(tot=min(s.tot + amount, NEED_CAP[0]), bal=min(s.bal + amount, PUA_COST))


def quest_tick(s, rules, pay=True):
    """first_quest.gd -> quest.gd update(): steps complete in dependency order; each pays its reward once (verb QUEST).
    Applied to its fixpoint after every event (the real game does one per tick; nothing else can happen in between that matters:
    every condition is monotone or re-checked live, see the note in the result file)."""
    while True:
        d = s.done
        new = None
        if not d & 1 and s.flag:
            new = 0
        elif not d & 2 and s.gp >= 1:          # A265.3: open from the start: the herd comes before the mound when the thief got away
            new = 1
        elif not d & 4 and d & 2 and s.gp >= 2:
            new = 2
        elif not d & 8 and d & 1 and s.mound == 1:
            new = 3
        elif not d & 16 and d & 4 and d & 8 and s.evolved and s.tot >= rules.need:
            new = 4
        if new is None:
            return s
        s = s._replace(done=d | (1 << new), **(gain(s, QUEST_DNA[new]) if pay else {}))


# ---- transitions: functions (state, rules) -> list of successor states. Each cites the C it abstracts. ------------------------------

TRANS = []


HARM = ("a friend grazer", "a bonded grazer outside the pack", "a not yet bonded grazer", "an ex-friend grazer", "the herd leader dies")
SPEND = ("the player spends all the DNA",)


def T(name):
    def deco(f):
        f.tname = name
        f.harm = name.startswith(HARM)
        f.spend = name.startswith(SPEND)
        TRANS.append(f)
        return f
    return deco


@T("raid fires: a scout leaves for the player's nest")
def raid_fires(s, r):
    # stage_nest.c raid_step: w->tick>=raid_t, first raid (raid_kind==WAIT): party = the smallest available raider, kept only if it is a 42 cm scout
    if s.raid != WAIT or s.mound:
        return []
    # with no scout left there is nobody on it: the same step ends it (hostile review 2)
    return [s._replace(raid=HOME, sin=1) if s.scouts > 0 else s._replace(raid=DONE, sin=0)]


@T("the scout reaches the player's nest (and steals the egg when the player has more than one)")
def scout_home(s, r):
    # raid_step: raid_kind==HOME and the scout within 3 m of setup.nest: `if(parts.eggs>1){eggs--;eggs_held++}`, raid_kind=RETURN
    if s.raid != HOME or not s.sin or s.mound:
        return []
    if s.eggs > 1:
        return [s._replace(raid=RETURN, eggs=s.eggs - 1, egg=SCOUT)]
    return [s._replace(raid=RETURN)]


@T("the scout reaches the mound with the egg")
def scout_mound(s, r):
    # raid_step: raid_kind==RETURN within 3 m of the mound: raid_kind=DONE, raider=0; eggs_held stays 1 (the egg is in the mound)
    if s.raid != RETURN or not s.sin or s.mound:
        return []
    return [s._replace(raid=DONE, sin=0, egg=MOUND if s.egg == SCOUT else s.egg)]


@T("the player hits the scout that carries the egg: the egg drops")
def hit_scout(s, r):
    # stage_nest.c cp_stage_raid_hit (event 35/2): eggs_held--, food_left=1, raid_kind=DONE, raider=0
    if s.raid != RETURN or not s.sin or s.egg != SCOUT:
        return []
    return [s._replace(raid=DONE, sin=0, egg=GROUND)]


@T("the scout dies (or is befriended) carrying the egg")
def scout_dies_carrying(s, r):
    # ALPHA-3 fix, raid_step: dead or bonded raider in the mask, raid_kind==RETURN and eggs_held: the egg drops where it stands (35/2).
    # Old rule: only `raider&=~bit`; raid_kind stays RETURN and the egg stays in eggs_held (in the mound).
    if s.raid != RETURN or not s.sin or s.egg != SCOUT:
        return []
    if r.bug:
        return [s._replace(scouts=s.scouts - 1, sin=0, egg=MOUND)]
    return [s._replace(scouts=s.scouts - 1, sin=0, egg=GROUND, raid=DONE)]


@T("the scout dies on its way to the nest (nothing carried)")
def scout_dies_empty(s, r):
    # raid_step: the bit leaves the mask; a scout sortie (HOME, RETURN) with nobody left on it is DONE in the same step (hostile review 2: it stayed
    # open for 2400 ticks and the herd waited for it). A sortie against the herd (GRAZER) goes on to its own end.
    if not s.sin or s.egg == SCOUT or s.scouts < 1:
        return []
    return [s._replace(scouts=s.scouts - 1, sin=0, raid=DONE if s.raid in (HOME, RETURN) else s.raid)]


@T("the scout gives its sortie up alive (it runs from the fight, or 900 ticks pass)")
def scout_gives_up(s, r):
    # stage_nest.c cp_stage_raid_quit (HOME only) and the CP_RAID_SORTIE_T end of raid_step (HOME, RETURN): DONE; an egg it holds is at the mound
    if s.raid not in (HOME, RETURN) or not s.sin or s.mound:
        return []
    return [s._replace(raid=DONE, sin=0, egg=MOUND if s.egg == SCOUT else s.egg)]


@T("a scout that is not on the raid dies")
def scout_dies_idle(s, r):
    if s.scouts - s.sin < 1:
        return []
    return [s._replace(scouts=s.scouts - 1)]


@T("the player picks the egg up from the ground")
def pickup(s, r):
    # stage_nest.c cp_stage_grazer_order, EAT with target 3300 on a raider nest with food_left: food_left=0, parts.eggs++, event 35/3
    if s.egg != GROUND or s.lost:
        return []
    return [quest_tick(s._replace(eggs=s.eggs + 1, egg=HOMEEGG, flag=1), r)]


@T("the raider mound is broken")
def mound_break(s, r):
    # stage_nest.c nest_break: state BROKEN, raid_kind=DONE, raider=0, parts.eggs+=eggs_held (egg back, NO event), pua found, +25 DNA.
    # A265.2: who bites it does not matter: the player, or the pack beside them (cp_stage_nest_mate_bite): both end in nest_break. The tie breaks it both ways.
    # A265.4: the raider that comes for the spined player afterwards (raid_kind SPINES) is a fight like any other: no egg, no task; the tie reads it as DONE.
    # quest.gd _remember: a broken raider mound sets egg_back (alpha fix). Old rule: it did not.
    if s.mound or s.lost:
        return []
    egg = s.egg
    eggs = s.eggs
    if egg in (SCOUT, MOUND):
        eggs += 1
        egg = HOMEEGG
    flag = s.flag if r.bug else 1
    return [quest_tick(s._replace(mound=1, raid=DONE, sin=0, egg=egg, eggs=eggs, flag=flag, **gain(s, NEST_DNA)), r)]


@T("a later raid (2400 ticks on) starts a sortie against the herd")
def sortie(s, r):
    # raid_step: tick>=raid_t again with raid_kind!=WAIT: raid_kind=GRAZER, a party of two; an egg that was on the scout is then only in the mound
    if s.raid == WAIT or s.mound:
        return []
    out = []
    egg = MOUND if s.egg == SCOUT else s.egg
    for sin in ((0, 1) if s.scouts > 0 else (0,)):
        out.append(s._replace(raid=GRAZER, sin=sin, egg=egg))
    return out


@T("the sortie ends (600 ticks)")
def sortie_end(s, r):
    if s.raid != GRAZER or s.mound:
        return []
    return [s._replace(raid=DONE, sin=0)]


@T("the player dies and hatches again (an egg is spent)")
def player_dies(s, r):
    # stage_parts.c cp_stage_parts_death: eggs--; at 0 the lineage is lost (parts.lost). review-rules R5: while the mound stands the last egg is never spent
    if s.lost:
        return []
    if s.eggs <= 1 and not s.mound:
        return [s]
    if s.eggs <= 1:
        return [s._replace(eggs=0, lost=1)]
    return [s._replace(eggs=s.eggs - 1)]


def friends(s):
    return s.gb + s.gp


def joins(s, pay_ally=True, first=False):
    """check_bond -> pack_add: a new friend joins the pack when there is room, else waits bonded (U); the ALLY reward is paid once per grazer.
    A263.3: the first friend of the lineage always joins: with a full pack a sibling goes home by itself (stage_world.c cp_stage_first_friend)."""
    if first and not room(s) and s.sp > 0:
        s = s._replace(sp=s.sp - 1, so=s.so + 1)
    if room(s):
        return s._replace(gp=s.gp + 1, **(gain(s, ALLY_DNA) if pay_ally else {}))
    return s._replace(gb=s.gb + 1, gn=s.gn + (1 if pay_ally else 0))


@T("the herd's first welcome and call: a grazer befriends")
def bond(s, r):
    # stage_nest.c grazer_step / cp_stage_grazer_order (beats, reeds, call), stage_social.c check_bond: leader alive and watching, opening_raid_resolved.
    # A243.1 (starting value): the call is offered while fewer than RITUAL_MAX LIVING friends (the old rule counted every grazer that ever bonded, so a
    # dead or lost friend used one of the two for good); the one befriended is any living, unbonded grazer that is not the leader, so a grazer whose bond
    # an attack broke can be befriended again (it pays no bond DNA a second time). +BOND_DNA once per grazer; joins the pack when there is room.
    if s.lost or not s.gl or not resolved(s):
        return []
    out = []
    if r.old_ritual:
        if s.ever >= RITUAL_MAX or s.gu < 1:
            return []
        s2 = s._replace(gu=s.gu - 1, ever=s.ever + 1, **gain(s, BOND_DNA))
        s2 = joins(s2)
        return [quest_tick(s2, r)]
    if friends(s) >= RITUAL_MAX:
        return []
    if s.gu > 0:
        s2 = s._replace(gu=s.gu - 1, **gain(s, BOND_DNA))
        # a friend that died leaves no trace in S, so "never a friend before" is not known when all of them are gone: both ways are followed
        if friends(s) == 0 and s.gx == 0:
            out.append(quest_tick(joins(s2, first=True), r))
        out.append(quest_tick(joins(s2), r))
    if s.gx > 0:
        # no bond DNA again; the ALLY reward was paid when it first joined (conservative: the model counts nothing for it)
        out.append(quest_tick(joins(s._replace(gx=s.gx - 1), pay_ally=False), r))
    return out


@T("U on a bonded grazer outside the pack: recruit")
def recruit(s, r):
    # stage_world.c cp_stage_order RECRUIT: bonded, within 15 m, pack_add (ERR_PACK_FULL when no room);
    # cp_stage_social_recruit_reward pays ALLY_DNA once per creature (`ever_bonded&2`): only a friend that was never in the pack pays
    if s.lost or s.gb < 1 or not room(s):
        return []
    out = []
    if s.gn > 0:
        out.append(quest_tick(s._replace(gb=s.gb - 1, gn=s.gn - 1, gp=s.gp + 1, **gain(s, ALLY_DNA)), r))
    if s.gb - s.gn > 0:
        out.append(quest_tick(s._replace(gb=s.gb - 1, gp=s.gp + 1), r))
    return out


@T("U on a grazer in the pack: it goes home (slot freed)")
def disband_friend(s, r):
    if s.lost or s.gp < 1:
        return []
    return [s._replace(gp=s.gp - 1, gb=s.gb + 1)]


@T("U on a sibling in the pack: it goes home (slot freed)")
def disband_sib(s, r):
    if s.lost or s.sp < 1:
        return []
    return [s._replace(sp=s.sp - 1, so=s.so + 1)]


@T("U on a sibling at home: it rejoins")
def rejoin_sib(s, r):
    if s.lost or s.so < 1 or not room(s):
        return []
    return [s._replace(so=s.so - 1, sp=s.sp + 1)]


@T("a friend grazer in the pack dies")
def friend_dies_pack(s, r):
    # stage_world.c fight end (CP_PACK_LEFT_DIED): the slot is freed, the grazer is gone (A243.1: it no longer counts against the ritual)
    if s.gp < 1:
        return []
    return [s._replace(gp=s.gp - 1)]


@T("a friend grazer in the pack is attacked by the player: the bond breaks")
def friend_attacked_pack(s, r):
    # stage_social.c cp_stage_social_on_fight (bond broken, trust 0): alive, unbonded, bonded once before
    if s.gp < 1:
        return []
    return [s._replace(gp=s.gp - 1, gx=s.gx + 1)]


@T("a bonded grazer outside the pack dies")
def friend_dies_out(s, r):
    if s.gb < 1:
        return []
    out = []
    if s.gn > 0:
        out.append(s._replace(gb=s.gb - 1, gn=s.gn - 1))
    if s.gb - s.gn > 0:
        out.append(s._replace(gb=s.gb - 1))
    return out


@T("a bonded grazer outside the pack is attacked by the player: the bond breaks")
def friend_attacked_out(s, r):
    if s.gb < 1:
        return []
    out = []
    if s.gn > 0:
        out.append(s._replace(gb=s.gb - 1, gn=s.gn - 1, gx=s.gx + 1))
    if s.gb - s.gn > 0:
        out.append(s._replace(gb=s.gb - 1, gx=s.gx + 1))
    return out


@T("a not yet bonded grazer (not the leader) dies")
def grazer_dies(s, r):
    if s.gu < 1:
        return []
    return [s._replace(gu=s.gu - 1)]


@T("an ex-friend grazer (its bond was broken) dies")
def exfriend_dies(s, r):
    if s.gx < 1:
        return []
    return [s._replace(gx=s.gx - 1)]


@T("the herd leader dies")
def leader_dies(s, r):
    # cp_stage_grazer_order answers only the leader (`a->target!=n->leader+1`), grazer_step `watched()` needs it alive.
    # A243.1: herd_lead() passes the lead to the living unbonded member of the lowest index, a never-bonded one first (the model keeps both outcomes
    # as "the successor is one of gu, else one of gx"); with none the herd has no leader until a grazer walks in.
    if not s.gl:
        return []
    if not r.old_leader:
        if s.gu > 0:
            return [s._replace(gu=s.gu - 1)]
        if s.gx > 0:
            return [s._replace(gx=s.gx - 1)]
    return [s._replace(gl=0)]


@T("the grazers the ritual lacks walk in together after 20 s")
def walk_in(s, r):
    # review-rules R4 (starting values), stage_nest.c herd_walk_in, CP_HERD_ARRIVE_T ticks after somebody is lacking: dead members of the herd are replaced
    # by new grazers 40 m out, as many as are lacking: a leader when there is none, and free grazers up to what the ritual still needs (RITUAL_MAX minus
    # the living friends). Disbanded friends and siblings are not "needed". (A243.1 had one a day, at dawn.)
    if r.old_walkin or s.lost:
        return []
    alive = s.gl + s.gu + s.gx + s.gb + s.gp
    if alive >= HERD:
        return []
    lack = max(0, max(0, RITUAL_MAX - friends(s)) - s.gu - s.gx) + (0 if s.gl else 1)
    n = min(lack, HERD - alive)
    if n == 0:
        return []
    if s.gl or r.old_leader:
        return [s._replace(gu=s.gu + n)]
    return [s._replace(gl=1, gu=s.gu + n - 1)]


@T("other DNA: a kill, a carcass, a find (12)")
def other_dna(s, r):
    if s.extra < 1 or s.lost:
        return []
    return [quest_tick(s._replace(extra=s.extra - 1, **gain(s, UNIT)), r)]


@T("the player spends all the DNA in the nest shop")
def spend_all(s, r):
    if s.bal == 0 or s.lost:
        return []
    return [s._replace(bal=0)]


@T("at the nest: edit with the spines and evolve (a new body, a new pack)")
def evolve(s, r):
    # stage_genome.c cp_stage_edit: at nest, dna_total>=NEED (first evolve), cost (pua) <= dna_balance, pua discovered (broken mound);
    # lineage_world.c cp_stage_evolve -> cp_stage_family_hatch: pack cleared, three new siblings join, bonds stay (grazers wait outside the pack)
    if s.lost or s.evolved or not s.mound or s.tot < r.need or s.bal < PUA_COST:
        return []
    s2 = s._replace(evolved=1, bal=s.bal - PUA_COST, gb=s.gb + s.gp, gp=0, sp=SIBS, so=0)
    return [quest_tick(s2, r)]


LOST = START._replace(eggs=0, raid=0, scouts=0, sin=0, egg=0, mound=0, flag=0, gl=0, gu=0, gx=0, ever=0, gb=0, gn=0, gp=0, sp=0, so=0, tot=0, bal=0,
                      extra=0, evolved=0, done=0, lost=1)


def successors(s, rules):
    out = []
    for f in TRANS:
        if (f.harm and not rules.harm) or (f.spend and not rules.spend):
            continue
        for t in f(s, rules):
            # a lost lineage is the end of the run: every such state is the same state (the done tasks are forgotten on purpose)
            out.append((f.tname, LOST if t.lost else t))
    return out


def sname(s):
    """Plain words for the facts of a state."""
    bits = [f"eggs with player {s.eggs}", f"raid {RNAME[s.raid]}", f"scouts alive {s.scouts}", f"the egg is {LNAME[s.egg]}",
            "mound broken" if s.mound else "mound alive",
            f"herd: leader {'alive' if s.gl else 'dead'}, free never-bonded {s.gu}, free ex-friends {s.gx}, bonded ever {s.ever}, bonded outside pack {s.gb}, in pack {s.gp}",
            f"siblings in pack {s.sp}, home {s.so}", f"DNA {s.tot} (spendable {s.bal})",
            "evolved" if s.evolved else "not evolved",
            "tasks done: " + (", ".join(t for i, t in enumerate(TASKS) if s.done >> i & 1) or "none")]
    if s.lost:
        bits.append("LINEAGE LOST")
    return "; ".join(bits)


# ---- exploration and properties ------------------------------------------------------------------------------------------------

def explore(rules):
    idx = {START: 0}
    states = [START]
    parent = [(-1, None)]
    edges = []          # (src, dst, name)
    q = deque([0])
    while q:
        i = q.popleft()
        s = states[i]
        for name, t in successors(s, rules):
            j = idx.get(t)
            if j is None:
                j = len(states)
                idx[t] = j
                states.append(t)
                parent.append((i, name))
                q.append(j)
            edges.append((i, j, name))
    return states, idx, parent, edges


def path_to(i, parent, states):
    steps = []
    while parent[i][0] >= 0:
        steps.append((parent[i][1], states[i]))
        i = parent[i][0]
    return steps[::-1]


def backward_reach(goal, n, edges):
    radj = [[] for _ in range(n)]
    for a, b, _ in edges:
        radj[b].append(a)
    seen = bytearray(n)
    q = deque()
    for i in range(n):
        if goal(i):
            seen[i] = 1
            q.append(i)
    while q:
        j = q.popleft()
        for a in radj[j]:
            if not seen[a]:
                seen[a] = 1
                q.append(a)
    return seen


def run(rules, label, verbose=True):
    states, idx, parent, edges = explore(rules)
    n = len(states)
    used = {}
    for a, b, name in edges:
        used[name] = used.get(name, 0) + 1
    failures = []
    out = print if verbose else (lambda *a, **k: None)
    unused = [f.tname for f in TRANS if f.tname not in used and (rules.harm or not f.harm) and (rules.spend or not f.spend)]
    out(f"[{label}] states {n}, transitions (edges) {len(edges)}, rules {len(TRANS)}, every rule used: "
        f"{'yes' if not unused else 'NO ' + str(unused)}")

    # invariants on every reachable state
    for i, s in enumerate(states):
        if s.lost:
            continue
        bad = []
        if s.sp + s.gp > PACK_MAX:
            bad.append("the pack holds more than three")
        if s.egg == SCOUT and not (s.raid == RETURN and s.sin):
            bad.append("the egg is on a scout that is not walking home with it")
        if s.egg == GROUND and s.raid not in (DONE, GRAZER):
            bad.append("an egg on the ground while the raid is not over")
        if s.mound and s.egg in (SCOUT, MOUND):
            bad.append("the mound is broken but still holds the egg")
        if s.eggs + (1 if s.egg else 0) > EGGS0:
            bad.append("more eggs than the player ever had (an egg in two places)")
        if s.gn > s.gb:
            bad.append("more never-recruited friends than friends outside the pack")
        if s.gl + s.gu + s.gx + s.gb + s.gp > HERD:
            bad.append("the herd is bigger than its starting size")
        if friends(s) > RITUAL_MAX:
            bad.append("more living friends than the ritual allows")
        if s.done & 16 and not (s.done & 4 and s.done & 8):
            bad.append("body change done before the second grazer and the nest")
        if (s.done & 4 and s.done & 8) and s.tot < rules.need:
            bad.append(f"second grazer and nest done but only {s.tot} lifetime DNA: the body change cannot start")
        if bad:
            failures.append(("invariant", i, "; ".join(bad)))
    # a task is never paid twice: every step that sets a done bit pays once (quest_tick); check no transition un-does a task
    for a, b, name in edges:
        sa, sb = states[a], states[b]
        if sb.lost:
            continue
        if sb.done & sa.done != sa.done:
            failures.append(("paid-twice", b, f"a task was un-done by '{name}'"))

    # no dead end: from every reachable state with the lineage alive, all tasks done is still reachable
    goal = backward_reach(lambda i: states[i].done == ALL_DONE, n, edges)
    dead = [i for i in range(n) if not states[i].lost and not goal[i]]
    # no stuck task: for every unfinished task some sequence of events finishes it
    stuck = {}
    for t, name in enumerate(TASKS):
        reach = backward_reach(lambda i, t=t: states[i].done >> t & 1, n, edges)
        stuck[name] = [i for i in range(n) if not states[i].lost and not states[i].done >> t & 1 and not reach[i]]
    lost_states = [i for i in range(n) if states[i].lost]
    lost_first = min(lost_states, key=lambda i: len(path_to(i, parent, states))) if lost_states else None

    out(f"[{label}] reachable states with the lineage alive: {n - len(lost_states)}; lineage lost: {len(lost_states)} "
        f"(the designed end of a run: a death with no egg left once the mound is broken)")
    out(f"[{label}] no dead end (all tasks done reachable from every reachable state, lineage alive): "
        f"{'PROVED' if not dead else 'FAILED, %d states' % len(dead)}")
    for name in TASKS:
        out(f"[{label}] no stuck task '{name}' (finished by some sequence from every reachable state where it is open): "
            f"{'PROVED' if not stuck[name] else 'FAILED, %d states' % len(stuck[name])}")
    out(f"[{label}] invariants (pack <= 3, an egg in one place only, no egg left in a broken mound, DNA >= need whenever the body change "
        f"opens, a task never undone): {'PROVED' if not failures else 'FAILED, %d' % len(failures)}")
    if lost_first is not None:
        out(f"[{label}] shortest way to lose the lineage: " + " -> ".join(nm for nm, _ in path_to(lost_first, parent, states)))
    ok = not dead and not any(stuck.values()) and not failures

    def show(title, i):
        out(f"  {title}")
        for k, (nm, st) in enumerate(path_to(i, parent, states), 1):
            out(f"    {k}. {nm}")
        out(f"    state: {sname(states[i])}")

    if dead:
        first = min(dead, key=lambda i: len(path_to(i, parent, states)))
        show(f"SHORTEST PATH TO A DEAD END ({len(dead)} dead states; from there 'all tasks done' can no longer be reached):", first)
    for name in TASKS:
        if stuck[name]:
            first = min(stuck[name], key=lambda i: len(path_to(i, parent, states)))
            show(f"SHORTEST PATH TO A STATE WHERE TASK '{name}' CAN NEVER FINISH ({len(stuck[name])} states):", first)
    if dead and rules.bug:
        # the owner's story: the scout dies carrying the egg (the shortest path above is just a mound broken with nothing stolen)
        story = [i for i in dead if any(nm.startswith("the scout dies (or is befriended)") for nm, _ in path_to(i, parent, states))]
        if story:
            first = min(story, key=lambda i: len(path_to(i, parent, states)))
            show("SHORTEST DEAD END THAT USES THE OWNER'S EVENT (the scout dies carrying the egg):", first)
    for kind, i, msg in failures[:3]:
        show(f"VIOLATION ({kind}): {msg}", i)
    return ok, n, len(edges), dead, stuck, states, parent


def quest_table():
    """The completion conditions as a table for the GDScript check (godot/game/tests/prologue_quest_tie.gd): for each combination of the facts a
    condition reads, the tasks the model says are done once everything that can complete has completed."""
    rows = []
    for pickup in (0, 1):
        for mound in (0, 1):
            for gp in (0, 1, 2):
                for evolved in (0, 1):
                    for tot in (NEED - 1, NEED):
                        s = START._replace(mound=mound, gp=gp, evolved=evolved, tot=tot, sp=0, flag=1 if (pickup or mound) else 0)
                        s = quest_tick(s, Rules(), pay=False)     # the GDScript check does not pay rewards, so the DNA stays as set
                        rows.append({"pickup": pickup, "mound": mound, "pack_grazers": gp, "evolved": evolved, "dna_total": tot, "done": s.done})
    return rows


def check_tie(rules, path):
    """Each line the real-core test printed:  TIE <case> <transition rule> | <pre> | <post>  (states as comma lists of the S fields).
    The model applies the same rule to the same pre state; its successors must contain the real post state."""
    fns = {f.tname: f for f in TRANS}
    bad = 0
    seen = set()
    n = 0
    started = False
    for line in open(path):
        if line.startswith("TIESTART "):
            opened = S(*[int(x) for x in line[9:].split(",")])
            ok = opened._replace(extra=START.extra, tot=START.tot, bal=START.bal) == START
            print(f"TIE {'ok  ' if ok else 'FAIL'} the state the real core opens in is the model's START" + ("" if ok else f": {sname(opened)}"))
            n += 1
            bad += not ok
            started = True
        if not line.startswith("TIE "):
            continue
        n += 1
        head, pre, post = [x.strip() for x in line[4:].split("|")]
        case, rule = head.split(" ", 1)
        if rule not in fns:
            print(f"TIE FAIL {case}: no model rule named '{rule}'")
            bad += 1
            continue
        a = S(*[int(x) for x in pre.split(",")])
        b = S(*[int(x) for x in post.split(",")])
        succ = [LOST if x.lost else x for x in fns[rule](a, rules)]
        b = LOST if b.lost else b
        # DNA: the real core also pays small incidental amounts (a species seen, a first step), so the model's DNA is a lower bound;
        # every other field must be equal
        ok = any(x._replace(tot=b.tot, bal=b.bal, extra=b.extra) == b and b.tot >= x.tot and b.bal >= x.bal for x in succ)
        seen.add(rule)
        print(f"TIE {'ok  ' if ok else 'FAIL'} {case}: {rule}")
        if not ok:
            bad += 1
            print(f"     real core after the event: {sname(b)}")
            print(f"     model after the same event: {[sname(x) for x in succ] or 'rule not enabled in the pre state'}")
            print(f"     pre: {sname(a)}")
    if not started:
        print("TIE FAIL the real core's opening state was not printed (TIESTART)")
        bad += 1
    missing = [f.tname for f in TRANS if f.tname not in seen]
    print(f"TIE checks: {n}, failed {bad}; model rules without a real-core check: {len(missing)}")
    for m in missing:
        print(f"   untied: {m}")
    return bad == 0


# ---- the ritual (review-rules R2, R3): a small model of its own ------------------------------------------------------------------------
# stage_nest.c cp_stage_grazer_order GIFT/EAT/BEFRIEND, grazer_step, scatter: beat 1 waits for the reed, beat 2 and 3 offer the call. There is ONE reed and it never
# grows back, so a herd that took it must never ask for it again: scatter() takes only beat 1 back (to 0), never 2 or 3. It is kept apart from the big model
# because it reads only the living friends (f) and the free grazers (u), and the big model would multiply its states by the beats.
# State: (bt beat 0..3, rd reeds 0..1, f living friends 0..2, u living free grazers 0..3). The leader lives (a dead leader is the big model's case).
RSTART = (1, 1, 0, 3)
R_GIFT = "the reed is picked and given to the leader"
R_BOND = "the call is answered: a grazer befriends"
R_SCARE = "the player scares the herd"


def reed_successors(s, keeps=True):
    """keeps=False: the rule before R3, a scared herd takes any beat back (with one reed that is a dead end)."""
    bt, rd, f, u = s
    out = []
    if bt == 1 and rd >= 1:
        out.append((R_GIFT, (2, rd - 1, f, u)))
    if bt >= 2 and f < RITUAL_MAX and u >= 1:
        out.append((R_BOND, (3, rd, f + 1, u - 1)))
    if f >= 1:
        out.append(("a friend dies", (bt, rd, f - 1, u)))
        out.append(("a friend is attacked: the bond breaks", (bt, rd, f - 1, u + 1)))
    if u >= 1:
        out.append(("a free grazer dies", (bt, rd, f, u - 1)))
    if 1 + f + u < HERD and u < max(0, RITUAL_MAX - f):
        out.append(("the grazers the ritual lacks walk in", (bt, rd, f, min(RITUAL_MAX - f, HERD - 1 - f))))
    if bt == 1 or (bt > 1 and not keeps):
        out.append((R_SCARE, (bt - 1, rd, f, u)))
    elif bt > 1:
        out.append((R_SCARE, s))
    if bt == 0:
        out.append(("a quiet approach", (1, rd, f, u)))
    return out


def run_reeds(keeps=True, label="ritual", verbose=True):
    """Every state reachable: two living friends must stay reachable (no dead end)."""
    out = print if verbose else (lambda *a, **k: None)
    idx = {RSTART: 0}
    states = [RSTART]
    parent = [(-1, None)]
    edges = []
    q = deque([0])
    while q:
        i = q.popleft()
        for name, t in reed_successors(states[i], keeps):
            j = idx.get(t)
            if j is None:
                j = len(states)
                idx[t] = j
                states.append(t)
                parent.append((i, name))
                q.append(j)
            edges.append((i, j, name))
    ok_goal = backward_reach(lambda i: states[i][2] == RITUAL_MAX, len(states), edges)
    dead = [i for i in range(len(states)) if not ok_goal[i]]
    out(f"[{label}] states {len(states)}, transitions {len(edges)}; two living friends reachable from every state: "
        f"{'PROVED' if not dead else 'FAILED, %d states' % len(dead)}")
    if dead:
        first = min(dead, key=lambda i: len(path_to(i, parent, states)))
        out("  SHORTEST PATH TO A DEAD END (the ritual can no longer end; SHORTEST PATH TO A DEAD END):")
        for k, (nm, st) in enumerate(path_to(first, parent, states), 1):
            out(f"    {k}. {nm}   -> beat {st[0]}, reeds {st[1]}, friends {st[2]}, free {st[3]}")
    return not dead


def check_reed_tie(path):
    """RTIE <case> <rule> | bt,rd,f,u | bt,rd,f,u : the real core's before/after must be among the reed model's successors of the same rule."""
    bad = n = 0
    seen = set()
    for line in open(path):
        if not line.startswith("RTIE "):
            continue
        n += 1
        head, pre, post = [x.strip() for x in line[5:].split("|")]
        case, rule = head.split(" ", 1)
        a = tuple(int(x) for x in pre.split(","))
        b = tuple(int(x) for x in post.split(","))
        succ = [t for nm, t in reed_successors(a) if nm == rule]
        ok = b in succ
        seen.add(rule)
        print(f"RTIE {'ok  ' if ok else 'FAIL'} {case}: {rule}")
        if not ok:
            bad += 1
            print(f"     pre {a} real post {b} model {succ}")
    need = {R_GIFT, R_BOND, R_SCARE}
    missing = need - seen
    print(f"RTIE checks: {n}, failed {bad}; ritual rules without a real-core check: {sorted(missing)}")
    return bad == 0 and not missing


BUGS = {"egg-in-mound": "the scout that dies carrying the egg leaves it in the mound (ALPHA-3)",
        "leader": "the herd leader's death is final (A243.1 old rule)",
        "ritual": "only two grazers can ever bond; a lost friend uses one for good (A243.1 old rule)",
        "walk-in": "no grazer ever walks in to replace a dead one (A243.1 old rule)",
        "reed": "a scared herd forgets the gift it took, and there is only one reed (R2 with the old scatter rule)"}


def main(argv):
    bug = None
    need = NEED
    tie = None
    for i, a in enumerate(argv):
        if a.startswith("--bug="):
            bug = a.split("=")[1]
            if bug not in BUGS:
                raise SystemExit("unknown --bug=%s; one of %s" % (bug, ", ".join(BUGS)))
        if a.startswith("--need="):
            need = int(a.split("=")[1])
        if a == "--check-tie":
            tie = argv[i + 1]
    NEED_CAP[0] = max(need, NEED)
    rules = herd_rules(bug, need)
    if tie:
        a = check_tie(rules, tie)
        b = check_reed_tie(tie)
        return 0 if a and b else 1
    if bug == "reed":
        print("prologue model: the ritual with the old scatter rule (a scared herd forgets the gift)")
        ok = run_reeds(keeps=False, label="old rule reed")
        print("RESULT:", "all properties hold" if ok else "PROPERTY VIOLATED (see the path above)")
        return 0 if ok else 1
    print(f"prologue model: rule set = {'OLD (' + bug + '): ' + BUGS[bug] if bug else 'this branch'}, DNA need for the body change = {need}")
    ok, n, e, *_ = run(rules, "old rule " + bug if bug else "this branch")
    ok = run_reeds() and ok
    print("RESULT:", "all properties hold" if ok else "PROPERTY VIOLATED (see the path above)")
    return 0 if ok else 1


def herd_rules(bug, need=NEED, harm=True, spend=False):
    """The rules of this branch with the herd harmed (a grazer or the leader dies, a friend is lost). Spending all the DNA in the shop is a separate
    harm to the DNA, not to the herd (finding 5 of EV-1): off unless asked for."""
    return Rules(bug=bug == "egg-in-mound", need=need, harm=harm, spend=spend, old_leader=bug == "leader", old_ritual=bug == "ritual",
                 old_walkin=bug == "walk-in")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
