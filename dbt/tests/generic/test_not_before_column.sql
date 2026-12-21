{#
    Falha nos registros em que a data da coluna é anterior à data de compare_column,
    como um pedido enviado antes de ser feito. Os registros com uma das datas nula são ignorados.
#}
{% test not_before_column(model, column_name, compare_column) %}

    select
        *
    from
        {{model}}

    where
        {{column_name}} is not null
        and {{compare_column}} is not null
        and {{column_name}} < {{compare_column}}

{% endtest %}
