{#
    Fato de vendas, uma linha por item de pedido, com os dados do pedido trazidos da stg_pedidos:
    - vl_bruto: preço praticado no item vezes a quantidade;
    - vl_desconto: valor bruto vezes o percentual de desconto, arredondado em centavos item a item,
      para que cada linha feche em centavos e a soma das linhas seja o total;
    - vl_liquido: valor bruto menos o desconto, sem o frete;
    - vl_frete_rateado: o frete pertence ao pedido e, repetido em cada item, seria multiplicado na soma.
      Por isso, é dividido igualmente entre os itens, truncado em centavos (trunc), e o primeiro item,
      pela ordem do código do produto, recebe a diferença, para que a soma dos itens feche com o frete
      do pedido. O frete de 32,38 do pedido 10248, com 3 itens, fica 10,80 + 10,79 + 10,79.
#}

with cte_itens as (
    select
        itens.cd_pedido                                                                                 as cd_pedido,
        itens.cd_produto                                                                                as cd_produto,
        pedidos.cd_cliente                                                                              as cd_cliente,
        pedidos.dt_pedido                                                                               as dt_pedido,
        pedidos.dt_entrega_prevista                                                                     as dt_entrega_prevista,
        pedidos.dt_envio                                                                                as dt_envio,
        pedidos.fl_enviado                                                                              as fl_enviado,
        itens.qt_vendida                                                                                as qt_vendida,
        itens.vl_preco_unitario                                                                         as vl_preco_unitario,
        itens.pc_desconto                                                                               as pc_desconto,
        cast(itens.vl_preco_unitario * itens.qt_vendida as decimal(10,2))                               as vl_bruto,
        cast(round(itens.vl_preco_unitario * itens.qt_vendida * itens.pc_desconto, 2) as decimal(10,2)) as vl_desconto,
        pedidos.vl_frete                                                                                as vl_frete,
        count(*) over (partition by itens.cd_pedido)                                                    as qt_itens_pedido,
        row_number() over (partition by itens.cd_pedido order by itens.cd_produto)                      as nr_item_pedido
    from
        {{ref('stg_itens_pedido')}} as itens

    left join {{ref('stg_pedidos')}} as pedidos on pedidos.cd_pedido = itens.cd_pedido
),

cte_frete_por_item as (
    select
        *,
        trunc(vl_frete / qt_itens_pedido, 2) as vl_frete_por_item
    from
        cte_itens
),

cte_valores as (
    select
        *,
        cast(vl_bruto - vl_desconto as decimal(10,2)) as vl_liquido,
        cast(
            case
                when nr_item_pedido = 1 then vl_frete - vl_frete_por_item * (qt_itens_pedido - 1)
                else vl_frete_por_item
            end
        as decimal(10,2))                             as vl_frete_rateado
    from
        cte_frete_por_item
)

select
    {{generate_sk(['cd_cliente'])}}                                           as sk_cliente,
    {{generate_sk(['cd_produto'])}}                                           as sk_produto,
    cd_pedido                                                                 as cd_pedido,
    dt_pedido                                                                 as dt_pedido,
    dt_entrega_prevista                                                       as dt_entrega_prevista,
    dt_envio                                                                  as dt_envio,
    fl_enviado                                                                as fl_enviado,
    qt_vendida                                                                as qt_vendida,
    vl_preco_unitario                                                         as vl_preco_unitario,
    pc_desconto                                                               as pc_desconto,
    vl_bruto                                                                  as vl_bruto,
    vl_desconto                                                               as vl_desconto,
    vl_liquido                                                                as vl_liquido,
    vl_frete_rateado                                                          as vl_frete_rateado,
    cast(vl_liquido + vl_frete_rateado as decimal(10,2))                      as vl_liquido_com_frete,
    {{audit_columns('gold')}}
from
    cte_valores