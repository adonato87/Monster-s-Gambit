# Monster's Gambit – working notes for Claude Code

- Rules source of truth: `GAME_DESIGN.md` (§ numbers). `Concept.txt` is the older tabletop concept; where they conflict the spec wins (see `docs/AMBIGUITIES.md`).
- Godot 4.8 / GDScript. Run tests: `./run_tests.sh [filter]`. Simulator: `./simulate.sh` (once KAN-017 lands).
- `scripts/core/` must stay pure: no `Node`, scenes, `Input`, or UI. All randomness goes through `Rng`. All `[T]` numbers come from `data/*.json` via `Config`.
- Board lifecycle (keep it live, not just at PR time):
  1. `GH=ghx tools/start_task.sh KAN-xxx slug` – syncs merged PRs → COMPLETE, refuses unless the task is TO DO, branches, pushes an IN PROGRESS board commit.
  2. Before committing: `update_board.py --set KAN-xxx TESTING` while the suite runs.
  3. `GH=ghx tools/open_pr.sh …` – syncs again, sets PR OPEN + URL, pushes.
  4. Every board run re-derives BACKLOG/TO DO from dependencies. New work found mid-task (spec issues, follow-ups) → `update_board.py --add KAN-0xx "title" --deps … --spec …` immediately.
- Task tracking: edit status with `python3 tools/update_board.py --set KAN-xxx "STATUS" [--pr URL]`; it regenerates `docs/KANBAN.md` and the table in `docs/PROGRESS.md`. Never hand-edit KANBAN.md.
- Workflow per task: branch `feature/KAN-xxx-slug` (branched from the previous task branch while PRs are unmerged; PR base is always `main`) → implement → `./run_tests.sh` → update docs → commit → push → PR (Task ID/name, summary, implementation, testing, limitations, acceptance criteria). Never commit to or force-push `main`; never merge PRs.
- Provisional rule assumptions are tagged `# ASSUMPTION A-xx` in code.
