{% set message_categories = ['accepted', 'scheduled', 'canceled', 'queued', 'sending', 'sent', 'failed', 'delivered', 'undelivered', 'receiving','received', 'read'] %}

with messages as (

    select *
    from {{ ref('int_twilio__messages') }}
),

account_history as (

    select *
    from {{ ref('stg_twilio__account_history' )}}
    where is_most_recent_record
),

message_aggregates as (

    select
        messages.source_relation,
        messages.account_id,
        account_history.friendly_name as account_name,
        account_history.status as account_status,
        account_history.type as account_type,
        messages.date_day,
        messages.date_week,
        messages.date_month,
        messages.price_unit,
        count(case
            when messages.direction like '%outbound%'
            then messages.message_id end)
            as total_outbound_messages,
        count(case
            when messages.direction like '%inbound%'
            then messages.message_id end)
            as total_inbound_messages,

        {% for m in message_categories %}
        count(case
            when messages.status like '{{ m }}'
            then messages.message_id end)
            as total_{{m}}_messages,
        {% endfor %}

        count(messages.message_id) as total_messages,
        round( cast(sum(messages.price) as {{ dbt.type_numeric() }}), 2) * -1 as total_messages_spend

    from messages
    left join account_history
        on messages.account_id = account_history.account_id
        and messages.source_relation = account_history.source_relation

    {{ dbt_utils.group_by(n=9) }}
)

{% if var('using_twilio_usage_record', True) %}
,
usage_record as (

    -- Twilio usage categories are hierarchical (e.g. sms-outbound rolls up into sms), and the
    -- totalprice category already sums every other category. Keeping only totalprice avoids
    -- counting the same spend more than once.
    select
        source_relation,
        account_id,
        start_date,
        round( cast(sum(price) as {{ dbt.type_numeric() }}), 2) as total_account_spend
    from {{ ref('stg_twilio__usage_record' )}}
    where lower(category) = 'totalprice'

    {{ dbt_utils.group_by(n=3) }}
)
{% endif %}

select
    message_aggregates.*

    {% if var('using_twilio_usage_record', True) %}
    , usage_record.total_account_spend
    {% endif %}

from message_aggregates
{% if var('using_twilio_usage_record', True) %}
left join usage_record
    on message_aggregates.account_id = usage_record.account_id
    and message_aggregates.source_relation = usage_record.source_relation
    and message_aggregates.date_day = usage_record.start_date
{% endif %}
