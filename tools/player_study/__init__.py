"""Player study: language models play the real game from a fresh install, one touch at a time, then
answer questions about it. Onlookers answer the same questions from one screenshot, which shows what
is guessable without any help. A judge scores the answers blind against tests/study/rubric.md.

Everybody runs isolated: no files, nothing about this project, no hint that they are observed. Claude
Code still tells every session the operating system, the (neutral) folder and the email address of the
account it is signed in with, which the Agent SDK uses. Results go to build/study/<name>/. Runs that
already have answers are kept, so a repeated command only fills the gaps.

    runner    plans the runs, starts them in parallel, keeps finished ones
    roles     who takes part (Player, Onlooker)           <- a new kind of participant goes here
    phone     the game as a toolbox: touches in, pictures out
    toolbox   what a set of tools looks like to a session <- a new set of tools implements this
    session   one conversation with a model; the only module that knows the Agent SDK
    grading   the answer key and the blind judge
    report    the player's timeline, lesson numbers and report.md
    records   the files these modules share

The prompts, questions, answer key and game driver are in tests/study/.
"""
