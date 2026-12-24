-- Canales entre el cliente y el servidor. Se crean igual en los dos lados,
-- como pide la API de NetChannel.
--   Interruptor  el cliente pide encender, apagar o el estado.
--   Aviso        el servidor cuenta a los clientes qué botín ha caído.

return {
    Interruptor = Ext.Net.CreateChannel(ModuleUUID, "Interruptor"),
    Aviso = Ext.Net.CreateChannel(ModuleUUID, "Aviso"),
}
