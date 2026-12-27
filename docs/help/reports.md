# Reports

Record a report with `plastic intent report ID PATH`. The file lives in the intent's
`resources/output/reports/`.

- Research, a comparison of options, a review or audit that is the work, and a proposal for a
  ruling get a report unasked.
- A plan, a delivery report or an explainer gets one only when the owner asks for it or
  `reports.mandatory` names it.
- Any other report or check goes to `resources/tmp/` and is never recorded.

Tell which case it is by the words of the request ("report", "artifact" and "html" ask for one;
"research", "compare", "audit" and "verify" name the work), by the intent's kind or title, and by
whether the result is a finding or code.

Record the delivery with `plastic intent note ID TEXT --kind Merged`, `Committed` or `Delivered`.
A Merged note starts with its branch: `BRANCH into BASE at COMMIT`.
