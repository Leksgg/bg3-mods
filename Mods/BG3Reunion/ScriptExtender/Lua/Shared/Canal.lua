-- Canal entre los atajos de teclado (cliente) y los viajes (servidor).
-- Se crea igual en los dos lados, como pide la API de NetChannel.

return {
    Viaje = Ext.Net.CreateChannel(ModuleUUID, "Viaje"),
}
