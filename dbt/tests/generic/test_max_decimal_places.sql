{#
    Falha nos registros em que o valor da coluna tem mais casas decimais que places, como um preço
    de 10,125 com places = 2. Usado nas colunas em ponto flutuante da Bronze que a Silver converte
    para decimal(10,2): um valor com mais casas seria arredondado na conversão, sem aviso.
    Os nulos são ignorados.
#}
{% test max_decimal_places(model, column_name, places=2) %}

    select
        *
    from
        {{model}}

    where
        {{column_name}} is not null
        -- compara o valor com ele mesmo arredondado em places casas: se o arredondamento muda o valor,
        -- ele tem mais casas que o permitido. O cast para numeric é necessário porque, no PostgreSQL,
        -- o round com casas decimais só aceita numeric.
        and cast({{column_name}} as numeric) <> round(cast({{column_name}} as numeric), {{places}})

{% endtest %}
