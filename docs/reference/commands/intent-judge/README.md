# plastic intent judge

Print the steps that start the judge of an intent.

```sh
plastic intent judge ID
```

| Argument or option | What it gives | Default |
| --- | --- | --- |
| `ID` | the intent | |

## The workflows of one call

![The workflows of one call of plastic intent judge](workflows.svg)

Each box is a workflow. The words between the boxes say when the call moves on, and the last boxes say how the call ends.

## The events of one call, step by step

![The events of one call of plastic intent judge](events.svg)

The boxes on the left run in order. The boxes on the right are the ways the call stops or ends at that step.

## What one call changes

This command changes nothing.

## What the agent workflow steps print

| Step | The text the agent gets |
| --- | --- |
| 3 | Start a separate judge agent that ran no node of the intent, a reasoning agent of the kind the harness picks. Give it its own name in PLASTIC_AGENT, as no agent judges its own work and plastic intent verdict refuses an agent that ran a node. Tell it to read spec.md and the findings of every node, check each done criterion against the delivered work and decide: accept when every criterion holds, revise when something falls short. It records the verdict with plastic intent verdict \<intent id> accept\|revise TEXT. A revise starts the next review round, and the third revise stops the intent for the owner, who can close it as done with plastic intent end \<intent id> REASON --owner, grant one more round with plastic intent grant or hand the last gap to a follow-up intent with plastic intent handover. Only the owner's word runs these commands. |

The command is `Plastic::Commands::Intent::Judge`, in [`commands/intent/judge.rb`](../../../../lib/plastic/commands/intent/judge.rb).
