{#
    Confere o rateio do frete pedido a pedido: a soma do frete rateado dos itens na ft_vendas
    precisa ser igual ao frete do pedido na stg_pedidos. A conciliação com a Bronze confere só o
    total, em que a sobra de um pedido pode compensar a falta de outro. Um pedido sem itens na fato
    também faz o teste falhar, porque o frete dele não chegaria à Gold.
    Retorna os pedidos em que a soma não fecha, com o frete do pedido e a soma dos itens.
#}

with cte_frete_rateado as (
    select
        cd_pedido             as cd_pedido,
        sum(vl_frete_rateado) as vl_frete_rateado
    from
        {{ref('ft_vendas')}}
    group by
        cd_pedido
)

select
    pedidos.cd_pedido      as cd_pedido,
    pedidos.vl_frete       as vl_frete_pedido,
    frete.vl_frete_rateado as vl_frete_itens
from
    {{ref('stg_pedidos')}} as pedidos

left join cte_frete_rateado as frete on frete.cd_pedido = pedidos.cd_pedido

where
    -- is distinct from, e não <>, por causa do nulo: um pedido sem itens na fato fica com a soma nula,
    -- e nulo <> valor dá nulo, o que descartaria a linha e deixaria o pedido passar sem aviso.
    frete.vl_frete_rateado is distinct from pedidos.vl_frete
