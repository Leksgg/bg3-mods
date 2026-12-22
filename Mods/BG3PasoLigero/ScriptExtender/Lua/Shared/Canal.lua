-- Canal entre el atajo de teclado (cliente) y el paso ligero (servidor).
-- Se crea igual en los dos lados, como pide la API de NetChannel.

return {
    Interruptor = Ext.Net.CreateChannel(ModuleUUID, "Interruptor"),
}
