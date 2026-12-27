# plastic store folders import

Take the folders of closed intents into the rows and remove them, after a check.

```sh
plastic store folders import [--dry-run]
```

| Argument or option | What it gives | Default |
| --- | --- | --- |
| `--dry-run` | do the import in a disposable copy and print the counts a real run would | `false` |

## The events of one call, step by step

![The events of one call of plastic store folders import](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

| What changes | Where | Reach |
| --- | --- | --- |
| The files of closed intents are read into rows, text into documents and the rest whole into sqlar | the database files of the store, in the store folder | stays on this machine |
| The files and folders of closed intents are removed once every file matches its row; a dry run changes a disposable copy only | the store folder | goes with the store |

Goes with the store: the files of the store carry the change, and `plastic store sync up` rebuilds it on another machine. The database files themselves stay on this machine.

The command is `Plastic::Commands::Store::Folders::Import`, in [`commands/store/folders/import.rb`](../../../../lib/plastic/commands/store/folders/import.rb).
