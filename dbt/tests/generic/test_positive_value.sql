{#
    Falha nos registros em que a coluna é zero ou negativa.
    Os nulos são ignorados, porque já são verificados pelo teste not_null.
#}
{% test positive_value(model, column_name) %}

    select
        *
    from
        {{model}}

    where
        {{column_name}} is not null
        and {{column_name}} <= 0

{% endtest %}
