select
    itens.cd_pedido         as cd_pedido,
    pedidos.dt_pedido       as dt_pedido,
    pedidos.cd_cliente      as cd_cliente,
    clientes.nm_empresa     as nm_empresa,
    itens.cd_produto        as cd_produto,
    produtos.nm_produto     as nm_produto,
    itens.qt_vendida        as qt_vendida,
    itens.vl_preco_unitario as vl_preco_venda,
    itens.pc_desconto       as pc_desconto
from
    {{ref('stg_itens_pedido')}} as itens

inner join {{ref('stg_pedidos')}} as pedidos on pedidos.cd_pedido = itens.cd_pedido
inner join {{ref('stg_clientes')}} as clientes on clientes.cd_cliente = pedidos.cd_cliente
inner join {{ref('stg_produtos')}} as produtos on produtos.cd_produto = itens.cd_produto

where
    itens.pc_desconto not in (0, 0.05, 0.10, 0.15, 0.20, 0.25)

order by
    pedidos.dt_pedido,
    itens.cd_pedido,
    itens.cd_produto
