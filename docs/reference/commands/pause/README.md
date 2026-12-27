# plastic pause

Pause Plastic for every agent: the hooks only say so, and every command that changes state refuses.

```sh
plastic pause
```

## The events of one call, step by step

![The events of one call of plastic pause](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

| What changes | Where | Reach |
| --- | --- | --- |
| The paused setting is written to the settings rows in plastic.db, and config.yml is printed from them | the Plastic home folder | stays on this machine |

The command is `Plastic::Commands::Pause`, in [`commands/pause.rb`](../../../../lib/plastic/commands/pause.rb).
