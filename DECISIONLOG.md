# Decision Log

## Using only the `totalprice` usage category for `total_account_spend`
Twilio's [usage records](https://www.twilio.com/docs/usage/api/usage-record#usage-categories) are reported in nested categories. For example, `sms-outbound-longcode` rolls up into `sms-outbound`, which rolls up into `sms`, and the `totalprice` category totals spend across every category. Adding up all categories would count the same spend several times.

For this reason, `total_account_spend` in `twilio__account_overview` uses only the `totalprice` category. If your `usage_record` table does not include `totalprice` rows, `total_account_spend` will be null. If you need spend for a specific category, we recommend querying `stg_twilio__usage_record` directly and filtering on `category`.

## `total_account_spend` only appears on days with message activity
`twilio__account_overview` is built from messages, with one row per account and day that has at least one message. Usage spend is joined onto those rows, so spend from days with no messages (for example, a phone number fee charged on a quiet day) is not included in the model. Use `stg_twilio__usage_record` if you need complete daily spend.
