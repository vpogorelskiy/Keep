---
name: xcode
description: Open the Keep workspace in Xcode. Run only when the user asks for it.
disable-model-invocation: true
allowed-tools: Bash(open:*), Bash(git rev-parse:*)
---

Open the project's Xcode workspace by running this from any directory inside the repo:

```bash
open "$(git rev-parse --show-toplevel)/ios/Keep.xcworkspace"
```

Don't do anything else. Reply with one line saying whether it opened.
