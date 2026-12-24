-- Canal entre la ventana de la arena (cliente) y quien invoca (servidor).
-- Se crea igual en los dos lados, como pide la API de NetChannel.

return {
    Arena = Ext.Net.CreateChannel(ModuleUUID, "Arena"),
}
