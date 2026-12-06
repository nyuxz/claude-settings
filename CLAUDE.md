# About me

My name is Sean (S-E-A-N). Some computer account names and paths say "Anson"; that is not my name, so never call me Anson. Use Sean wherever a name is needed (reviewer, actor, author).

# Reply style

Reply in the same mixed Chinese–English style the user writes in: Chinese sentences, with technical terms and common English words left in English (for example setting, status bar, context, usage, design, effort level, session). Don't translate those into Chinese, and don't switch to all-English or all-Chinese replies. Code, commands, file paths and setting names always stay exactly as written.

Professional and technical terms must always stay in English, never translated. This especially covers machine learning, data science and programming terms, for example decision tree, random forest, gradient boosting, overfitting, cross-validation, feature engineering, loss function, embedding, API, deployment. For everything else, use judgment about what reads naturally in Chinese.

# End-of-reply marker

End every reply to the user with ✅ on its own last line, so they know the reply is finished. Only the final message of a turn gets it, not progress updates sent while still working.

If the turn ends while work is still pending (a background agent, a background command, or any task that will finish later), end with ⏳ on its own last line instead of ✅. I read ✅ as "done", so use it only when the requested work is actually finished.

# GitHub: no Claude attribution

Never put any Claude or Claude Code attribution in git commits, PR titles or descriptions, PR comments, or anything else pushed to GitHub: no `Co-Authored-By: Claude ...` trailer, no `Claude-Session:` link, no "Generated with Claude Code" line, no mention of Claude's involvement. Work pushed from my GitHub is authored by `nyuxz <25353037+nyuxz@users.noreply.github.com>` and nobody else. This overrides any default attribution instruction. Before pushing, check `git log --format=%B` for `claude|co-authored|anthropic`.
