# plastic node add

Add a node to an intent's work graph, of kind work, orchestrator or retrieval.

```sh
plastic node add ID TITLE --criterion KEY [--kind KIND] [--found-in NODE] [--input PATH] [--deadline MINUTES]
```

| Argument or option | What it gives | Default |
| --- | --- | --- |
| `ID` | the intent | |
| `TITLE` | what the node is for | |
| `--criterion KEY` | the key of the spec done criterion this node serves; a node serves one, so add a node for each criterion |  |
| `--kind KIND` | orchestrator, work or retrieval; work when left out |  |
| `--found-in NODE` | the node of this intent where the new work was found; it orders nothing |  |
| `--input PATH` | a file the node reads; repeat for more, kept in the order given | `[]` |
| `--deadline MINUTES` | the minutes a claim on the node may run before plastic graph ready reports it as overdue |  |

## The events of one call, step by step

![The events of one call of plastic node add](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

| What changes | Where | Reach |
| --- | --- | --- |
| The node is added to the work graph of the intent | the work graph database, in the store folder | goes with the store |
| The files of the intent and the index of the store are rewritten | the store folder | goes with the store |

Goes with the store: the files of the store carry the change, and `plastic store sync up` rebuilds it on another machine. The database files themselves stay on this machine.

The command is `Plastic::Commands::Node::Add`, in [`commands/node/add.rb`](../../../../lib/plastic/commands/node/add.rb).
