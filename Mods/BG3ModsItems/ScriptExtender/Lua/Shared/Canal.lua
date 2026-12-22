-- Canal entre la ventana (cliente) y quien entrega el objeto (servidor).
-- Se crea igual en los dos lados, como pide la API de NetChannel.

return {
    Pedido = Ext.Net.CreateChannel(ModuleUUID, "Pedido"),
}
