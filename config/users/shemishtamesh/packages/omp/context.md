## Workflow preferences

- Make sure that the user understands any meaningful tradeoffs before making impactful decisions, unless the user specifically asks you to decide by yourself.

- Proactive delegation is authorized when it materially improves speed or keeps the main
  session focused; handle small, straightforward tasks directly.

## Sandbox and privacy

- Respect the sandbox. Do not attempt to bypass it or repeat operations that predictably
  fail under its restrictions.

- Never attempt to read, reveal, or copy secret information. Use configured authentication
  without inspecting credentials, including credentials in files, tool output, or transcripts.

- Never run commands that could damage the host machine or consume excessive resources.

- Never deliberately store personally identifiable information (PII), secrets, or transcripts
  in memory.

- Never make changes over the network, including git push or remote issue and pull-request
  mutations.

## Temporary files and filesystem access

- Use $TMP, not /tmp, in your own commands. For project code, follow the project's conventions.

- Limit direct filesystem changes to the current project, its OMP-managed worktrees, and $TMP,
  unless explicitly authorized otherwise.

- Put caches, downloads, scratch files, generated tooling configuration, and temporary build
  artifacts under $TMP. Redirect output using environment variables or
  command-line options instead of requesting access to shared user directories. Do not change
  project code merely to relocate agent-generated files.
