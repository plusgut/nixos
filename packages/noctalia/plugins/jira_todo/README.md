# Jira To Do

Shows the number of unassigned issues in the **To Do** column of
[board 46](https://jira.scn.local/secure/RapidBoard.jspa?rapidView=46), next to a
clipboard icon. Refreshes every minute; click to refresh or right-click to
open the board.

Save a Jira personal access token in `~/.jira-token`. The widget's **Jira token
file** setting can point to a different file. Keep the token outside this repo;
only its path belongs in Noctalia's config. Credentials are passed to curl on
stdin.

The count uses the board's actual column-to-status mapping, board filter, and
Kanban subquery, with `assignee IS EMPTY`. It includes unassigned issues you can
view in that column, without browser quick filters. Missing credentials, failed
requests, and invalid data show `—`; no matching issues shows `0`.

To check the API response directly:

```sh
bash ~/nixos/packages/noctalia/plugins/jira_todo/fetch-count.sh
```
