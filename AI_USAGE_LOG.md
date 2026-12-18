# AI usage log

**Summary of Claude use (Challenge 1)**

We split Challenge 1 into separate parts with agreed input and output formats. One Claude chat handled the setup admin, generating the team guide and starter templates so everyone could get going quickly. This second chat served as our assistant and backup so we wouldn't get stuck if any part fell behind.

Some of us worked through the MATLAB onboarding first and wrote our own code consistently throughout the challenge, using Claude as an assistant to debug what we wrote and help us learn MATLAB as we went. We asked it to keep any explanations and examples simple and step by step so we could understand and explain every line. We also used it to check how the scripts connect, how to read outputs, and where functions belong in a MATLAB file. Claude initially told us functions always have to go at the end of a script, which was based on older MATLAB versions. Checking the current MathWorks docs showed that R2024a relaxed this rule (functions can now go almost anywhere except inside an `if` statement or a loop). We still kept them at the bottom so the script runs on older versions too. We also picked up MATLAB's comment formatting for lists and using `~` for unused inputs.

Across the pipeline, Claude supported our coding rather than replacing it:

* For `chooseOffers` and its sandbox, we worked through the profit maths together and Claude explained what the implementation could look like, rather than writing the whole thing for us.
* We wrote the model and its sandbox ourselves, with Claude helping debug, review, and tidy them up.
* Where parts of the pipeline had gaps or hit delays, Claude assisted with drafting and debugging, including `buildFeatures` (which we updated with our own data exploration findings), the data exploration script (built around patterns we had already spotted), `allocateBudget` (when network issues slowed that part down), and `validateModel` (needed for our validation sandbox).

Since Claude can't run MATLAB, we ran every script locally and pasted the outputs and errors back. Looking at those runs, it helped us catch a few bugs:

* taking the log of days since last payment actually made that feature worse
* missing values in the late-payment count would have been mapped to the worst value (4)
* the profit check in the model sandbox didn't match the brief's formula
* the validation function was missing

At the end, Claude helped tidy up the code, combine everything into one submission script, and draft the README from our results.

All the main calls were ours, including which exploration features to add, dropping the unnecessary data guards, naming the functions, setting the comment style, and deciding what went into the final submission.