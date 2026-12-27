# plastic intent report

Record a report of an intent so the sync reads it.

```sh
plastic intent report ID PATH
```

| Argument or option | What it gives | Default |
| --- | --- | --- |
| `ID` | the intent | |
| `PATH` | the report under resources/output/reports/, as a path inside the intent folder or as its absolute path | |

## The events of one call, step by step

![The events of one call of plastic intent report](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

| What changes | Where | Reach |
| --- | --- | --- |
| A new or changed report is recorded, read into the rows and listed under Reports in the outcome; an unchanged one only has its Reports line rewritten when the setting changed its form | the knowledge graph database, in the store folder | goes with the store |
| The files of the intent and the index of the store are rewritten | the store folder | goes with the store |

Goes with the store: the files of the store carry the change, and `plastic store sync up` rebuilds it on another machine. The database files themselves stay on this machine.

The command is `Plastic::Commands::Intent::Report`, in [`commands/intent/report.rb`](../../../../lib/plastic/commands/intent/report.rb).
