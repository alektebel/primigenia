@AGENTS.md

# Claude-specific

## Start of every session
1. Read `docs/STATUS.md`.
2. Read the tracker: `ArtifactData list` on collections `tests` and `decisions` of https://claude.ai/artifact/AVN2K7HLTX7c8fzZPgAvuR. Copy every newly decided row into `docs/DESIGN.md` (with date and tracker id) and set its `recorded_in`. A test marked Failed reopens its task.
3. Read the owner's in-game feedback: `python3 tools/feedback/questions.py pull-answers` (copy decisions to the tracker/DESIGN.md) and `python3 tools/feedback/notes.py list` (each open note becomes a task or a tracker row).
4. Run `tools/agents/agents.sh status` and restart jobs the shutdown killed (`tools/agents/agents.sh restart <job>`), only the ones STATUS.md lists as running.
5. Tell the owner in a few lines: what changed since last session, what waits on them.

## End of every session ("wrap up")
1. Every running agent commits WIP to its branch.
2. Rewrite `docs/STATUS.md` (keep it one page: done, in flight, next, waiting on owner, next free ids).
3. Add new tests and decisions to the tracker.
4. Memory holds pointers only; history lives in git.

## Delegation
- Implementation: Agent tool with model `sonnet` (give it its worktree path), or Codex: `codex exec -m gpt-6.1-sol -s workspace-write --add-dir /home/diego/Desarrollo/cpore/.git "<brief>" < /dev/null` from the worktree.
- Hard planning: Agent model `opus`; Fable only when Opus is stuck.
- Opus may also write code where a Sonnet agent is stuck or the task is hard (owner 2026-12-21: "switch the sonnets to opus if needed"); this relaxes "Opus and Fable plan; they do not write project code" in `AGENTS.md` for Opus subagents only. Fable still does not write project code.
- Keep at most 6 Claude implementation agents at once (owner 2026-12-20: "sube a mas agentes en paralelo, para las remaining tasks"; 6 is Claude's reading, the owner gave no number; it was 3).
