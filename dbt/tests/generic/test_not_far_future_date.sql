{#
    Falha nos registros com data mais de max_days_ahead dias à frente da data atual,
    como um pedido com o ano digitado errado. A tolerância padrão de 1 dia evita
    alerta falso causado pela diferença de fuso horário entre a origem e o banco.
#}
{% test not_far_future_date(model, column_name, max_days_ahead=1) %}

    select
        *
    from
        {{model}}

    where
        {{column_name}} is not null
        and {{column_name}} > current_date + interval '{{max_days_ahead}} days'

{% endtest %}
