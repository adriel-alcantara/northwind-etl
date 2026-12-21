with cte_precos as (
    select
        itens.cd_pedido         as cd_pedido,
        pedidos.dt_pedido       as dt_pedido,
        itens.cd_produto        as cd_produto,
        produtos.nm_produto     as nm_produto,
        itens.vl_preco_unitario as vl_preco_venda,
        produtos.vl_preco_atual as vl_preco_cadastro
    from
        {{ref('stg_itens_pedido')}} as itens

    inner join {{ref('stg_pedidos')}} as pedidos on pedidos.cd_pedido = itens.cd_pedido
    inner join {{ref('stg_produtos')}} as produtos on produtos.cd_produto = itens.cd_produto

    where
        itens.vl_preco_unitario <> produtos.vl_preco_atual
)

select
    cd_pedido                                                                                 as cd_pedido,
    dt_pedido                                                                                 as dt_pedido,
    cd_produto                                                                                as cd_produto,
    nm_produto                                                                                as nm_produto,
    vl_preco_venda                                                                            as vl_preco_venda,
    vl_preco_cadastro                                                                         as vl_preco_cadastro,
    cast(vl_preco_venda - vl_preco_cadastro as decimal(10,2))                                 as vl_diferenca,
    cast(round((vl_preco_venda - vl_preco_cadastro) / vl_preco_cadastro, 4) as decimal(10,4)) as pc_diferenca
from
    cte_precos

order by
    dt_pedido,
    cd_pedido,
    cd_produto
