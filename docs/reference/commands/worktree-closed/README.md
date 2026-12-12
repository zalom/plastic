# plastic worktree closed

List the worktrees that done or abandoned intents left, with the steps that close each.

```sh
plastic worktree closed [--stores LIST]
```

| Argument or option | What it gives | Default |
| --- | --- | --- |
| `--stores LIST` | the stores to read, comma separated: registered projects or global; the call's own store when left out |  |

## The workflows of one call

![The workflows of one call of plastic worktree closed](workflows.svg)

Each box is a workflow. The words between the boxes say when the call moves on, and the last boxes say how the call ends.

## The events of one call, step by step

![The events of one call of plastic worktree closed](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

This command changes nothing.

## What the agent workflow steps print

| Step | The text the agent gets |
| --- | --- |
| 3 | Remove each worktree listed above from its repository, and delete its branch once it is merged. Version control refuses a worktree with uncommitted changes and a branch that is not merged: keep it, never force it, and name it to the owner as a stop. Use version control, such as Git, as the project's AGENTS.md or CLAUDE.md defines it, or as the project's history shows when neither does. Plastic runs no version control command, and the closed intent stays as it is. |

The command is `Plastic::Commands::Worktree::Closed`, in [`commands/worktree/closed.rb`](../../../../lib/plastic/commands/worktree/closed.rb).
