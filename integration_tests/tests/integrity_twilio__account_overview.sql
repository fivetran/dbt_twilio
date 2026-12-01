{{ config(
    tags="fivetran_validations",
    enabled=var('fivetran_validation_tests_enabled', false)
) }}

-- this test ensures twilio__account_overview counts each message once and does not inflate spend through join fan-out
with source_messages as (

    select
        count(distinct message_id) as total_messages
    from {{ target.schema }}_twilio_dev.int_twilio__messages
),

{% if var('using_twilio_usage_record', True) %}
source_usage as (

    select
        sum(price) as total_account_spend
    from {{ target.schema }}_twilio_dev.stg_twilio__usage_record
    where lower(category) = 'totalprice'
),
{% endif %}

model as (

    select
        count(*) as row_count,
        sum(total_messages) as total_messages
        {% if var('using_twilio_usage_record', True) %}
        , sum(total_account_spend) as total_account_spend
        {% endif %}
    from {{ target.schema }}_twilio_dev.twilio__account_overview
)

select
    model.total_messages as model_total_messages,
    source_messages.total_messages as source_total_messages
    {% if var('using_twilio_usage_record', True) %}
    , model.total_account_spend as model_total_account_spend
    , source_usage.total_account_spend as source_total_account_spend
    {% endif %}
from model
cross join source_messages
{% if var('using_twilio_usage_record', True) %}
cross join source_usage
{% endif %}
where model.total_messages != source_messages.total_messages
    {% if var('using_twilio_usage_record', True) %}
    -- the model only carries spend for days with messages, so it can be lower than the source but never higher.
    -- allow half a cent per row for the rounding applied to each row.
    or model.total_account_spend > source_usage.total_account_spend + (0.005 * model.row_count)
    {% endif %}
