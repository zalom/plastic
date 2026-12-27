# Plastic

Plastic is the record of work, run as `plastic`. `plastic help` lists the commands and chapters,
and `plastic help COMMAND` gives a command's options.

Run every command without asking; a person makes only decisions and sets the direction. A command
ends with `because:`, and `next:` names what to run unless asked otherwise. A refusal (exit 3) says
whose step it is: do what it says, never retry with a flag.

"Continue" means `plastic graph resume`, "Load project X" means `plastic project load X`, and new
work starts with `plastic intent new`. Run `plastic search TERMS` before re-deciding anything.

Plastic never runs git or any other tool: you run them, with the paths it prints.
