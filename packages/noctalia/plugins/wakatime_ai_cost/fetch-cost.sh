#!/usr/bin/env bash
set -euo pipefail

# Pass credentials on stdin so they never appear in process arguments.
wakatime-cli --config-read api_key \
  | jq -Rers '
      rtrimstr("\n") | rtrimstr("\r")
      | if length == 0 then error("Missing WakaTime API key")
        else "user = " + ((. + ":") | @json)
        end
    ' \
  | curl --disable --config - --fail --silent --show-error \
      --connect-timeout 5 --max-time 20 \
      'https://api.wakatime.com/api/v1/users/current/summaries?range=Today' \
  | jq -ce '
      .data[0]
      | {
          date: .range.date,
          timezone: .range.timezone,
          cost: .grand_total.ai_model_total_cost,
          models: .grand_total.ai_model_costs
        }
    '
