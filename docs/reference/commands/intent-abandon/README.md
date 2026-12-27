# plastic intent abandon

Close an intent that will not ship once outcome.md records the revert, or print the revert steps.

```sh
plastic intent abandon ID
```

| Argument or option | What it gives | Default |
| --- | --- | --- |
| `ID` | the intent | |

## The workflows of one call

![The workflows of one call of plastic intent abandon](workflows.svg)

Each box is a workflow. The words between the boxes say when the call moves on, and the last boxes say how the call ends.

## The events of one call, step by step

![The events of one call of plastic intent abandon](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

| What changes | Where | Reach |
| --- | --- | --- |
| The intent is marked abandoned | the work graph database, in the store folder | goes with the store |
| With store.keeps database_only, the files of the folder are read into rows | the database files of the store, in the store folder | stays on this machine |
| With store.keeps database_only, the folder is removed once every file matches its row | the store folder | goes with the store |
| The files of the intent and the index of the store are rewritten | the store folder | goes with the store |

Goes with the store: the files of the store carry the change, and `plastic store sync up` rebuilds it on another machine. The database files themselves stay on this machine.

## What the agent workflow steps print

| Step | The text the agent gets |
| --- | --- |
| 4 | Use version control, such as Git, as the project's AGENTS.md or CLAUDE.md defines it, or as the project's history shows when neither does: undo what intent \<intent id> changed and revert any commit that reached the base. Plastic runs no version control command; it records what you write. |
| 5 | Write why the intent is dropped with plastic intent outcome \<intent id> --from FILE. Record the reason with plastic intent note \<intent id> 'superseded by intent \<id>' --kind Abandoned, or plastic intent note \<intent id> 'dropped because \<reason>' --kind Abandoned, and the revert with plastic intent note \<intent id> '\<what was undone, or nothing delivered>' --kind Reverted. Then run plastic intent abandon \<intent id> again. |
| 10 | Stop the processes and the agents that intent \<intent id> started: servers, watchers, background jobs and subagents. Plastic runs none of them and stops none of them. |
| 11 | Remove the worktree of intent \<intent id> at \<worktree path> from the repository at \<worktree repo>. Version control refuses a worktree with uncommitted changes: keep it, never force the removal, and name it to the owner as a stop. |
| 12 | Delete the branch \<worktree branch> of the repository at \<worktree repo> once it is merged. Version control refuses a branch that is not merged: keep it, never force the deletion, and name it to the owner as a stop. Use version control, such as Git, as the project's AGENTS.md or CLAUDE.md defines it, or as the project's history shows when neither does. Plastic runs no version control command. |

The command is `Plastic::Commands::Intent::Abandon`, in [`commands/intent/abandon.rb`](../../../../lib/plastic/commands/intent/abandon.rb).
