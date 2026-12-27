# plastic unpause

Turn Plastic back on after plastic pause.

```sh
plastic unpause
```

## The events of one call, step by step

![The events of one call of plastic unpause](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

| What changes | Where | Reach |
| --- | --- | --- |
| The paused setting is written to the settings rows in plastic.db, and config.yml is printed from them | the Plastic home folder | stays on this machine |

The command is `Plastic::Commands::Unpause`, in [`commands/unpause.rb`](../../../../lib/plastic/commands/unpause.rb).
