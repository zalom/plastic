# Plastic

Plastic is the record of work and runs only as the `plastic` command. `plastic help` lists the
commands and chapters, and `plastic help COMMAND` gives one command's options.

Every command ends with `next:`, which you run unless asked otherwise, and `because:`, which says
why. A refusal (exit 3) says whose step it is: do what it says, and never retry with a flag.

"Continue" means `plastic graph resume`. "Load project X" means `plastic project load X`. New work
starts with `plastic intent new`. Run `plastic search TERMS` before re-deciding anything.

Plastic never runs git or any other tool: you run them, with the paths it prints.
