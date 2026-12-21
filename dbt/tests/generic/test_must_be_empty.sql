{#
    Falha quando o modelo tem algum registro.
    Usado nas auditorias, que listam os registros que precisam ser analisados.
#}
{% test must_be_empty(model) %}

    select
        *
    from
        {{model}}

{% endtest %}
