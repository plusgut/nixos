#!/usr/bin/env bash
set -euo pipefail

token_file=${1:-"$HOME/.jira-token"}
board_api='https://jira.scn.local/rest/agile/1.0/board/46'

if [[ ! -r "$token_file" ]]; then
  printf '%s\n' 'Jira token file is missing or unreadable.' >&2
  exit 1
fi

jira_get() {
  # Pass the token on stdin, never in process arguments or request URLs.
  jq -nre --rawfile token "$token_file" '
    $token | gsub("^\\s+|\\s+$"; "")
    | if length == 0 or test("[\\r\\n]") then error("Invalid Jira token file")
      else "header = " + (("Authorization: Bearer " + .) | @json)
      end
  ' | curl --disable --config - --fail --silent --show-error \
      --connect-timeout 5 --max-time 10 --header 'Accept: application/json' "$@"
}

column=$(jira_get "$board_api/configuration" | jq -ce '
  . as $board
  | [.columnConfig.columns[] | select((.name | ascii_downcase) == "to do")] as $columns
  | if ($columns | length) != 1 then error("Expected one To Do column on board 46")
    elif ($columns[0].statuses | type) != "array" then error("Missing column statuses")
    else {
      board: $board.name,
      column: $columns[0].name,
      statuses: ($columns[0].statuses | map(.id | tostring) | unique),
      subquery: ($board.subQuery.query // "")
    }
    end
  | if all(.statuses[]; test("^[0-9]+$")) then . else error("Invalid Jira status ID") end
')

if [[ $(printf '%s' "$column" | jq '.statuses | length') == 0 ]]; then
  # An existing column with no mapped statuses really is empty.
  printf '%s' "$column" | jq -c '{board, column, count: 0}'
  exit 0
fi

jql=$(printf '%s' "$column" | jq -r '
  "status in (" + (.statuses | join(",")) + ") AND assignee IS EMPTY"
  + (if .subquery == "" then "" else " AND (" + .subquery + ")" end)
')

# The board endpoint applies the board filter. Restrict it to unassigned issues
# in the column and Kanban subquery, using total rather than the page size.
count=$(jira_get "$board_api/issue" --get \
  --data-urlencode "jql=$jql" --data-urlencode 'maxResults=1' --data-urlencode 'fields=key' \
  | jq -er '.total | if type == "number" and . >= 0 and floor == . then . else error("Missing Jira issue count") end')

printf '%s' "$column" | jq -c --argjson count "$count" '{board, column, count: $count}'
