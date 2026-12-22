-- Pruebas de los efectos de un objeto, sin el juego: luajit tests/test_efectos.lua
-- (desde la raíz del repositorio).

local Efectos = dofile("Mods/BG3ModsItems/ScriptExtender/Lua/Shared/Efectos.lua")
local Catalogo = dofile("Mods/BG3ModsItems/ScriptExtender/Lua/Shared/Catalogo.lua")

local fallos, pasadas = 0, 0

local function prueba(nombre, fn)
    local ok, err = pcall(fn)
    if ok then
        pasadas = pasadas + 1
    else
        fallos = fallos + 1
        print("FALLA: " .. nombre .. "\n  " .. tostring(err))
    end
end

local function igual(obtenido, esperado, que)
    if obtenido ~= esperado then
        error(string.format("%s: se esperaba «%s» y salió «%s»", que or "valor", tostring(esperado), tostring(obtenido)), 2)
    end
end

-- Textos tal como los devuelve el juego (leídos el 2026-12-22).
local TEXTOS = {
    MAG_Fire_UnarmedAttack_Passive = {
        nombre = "Puños de fuego dracónico",
        descripcion = "Tus ataques sin armas infligen [1] adicional.",
        params = "DealDamage(1d4, Fire)",
    },
    Projectile_MAG_ScorchingRay_3 = {
        nombre = "Rayo abrasador",
        descripcion = "Lanzas [2] rayos de fuego. Cada rayo inflige [1].",
        params = "DealDamage(2d6,Fire);4",
    },
    WeaponMasterySap = {
        nombre = "Maestria: Aturdir",
        descripcion = 'Esa criatura tiene <LSTag Tooltip="Disadvantage">Desventaja</LSTag> a [1].',
        params = "Distance(3)",
    },
    PasivaSinNombre = { nombre = "", descripcion = "no debe salir" },
    PasivaDeRelleno = { nombre = "%%% Mag Shield Amulet Resource", descripcion = "no debe salir" },
    PasivaSinDescripcion = { nombre = "Solo nombre" },
}
local function buscar(nombre) return TEXTOS[nombre] end

prueba("partir respeta los paréntesis", function()
    local p = Efectos.partir("A(1,2);B;;C(x(y;z));", ";")
    igual(#p, 3)
    igual(p[1], "A(1,2)")
    igual(p[2], "B")
    igual(p[3], "C(x(y;z))")
    igual(#Efectos.partir(nil, ";"), 0)
    igual(#Efectos.partir("", ";"), 0)
    igual(Efectos.partir(" a , b ", ",")[2], "b")
end)

prueba("rango convierte dados", function()
    igual(Efectos.rango("1d8"), "1~8")
    igual(Efectos.rango("2d6"), "2~12")
    igual(Efectos.rango("2d6+1"), "3~13")
    igual(Efectos.rango("1d4 + 2"), "3~6")
    igual(Efectos.rango("2d4-1"), "1~7")
    igual(Efectos.rango("5"), "5")
    igual(Efectos.rango("LevelMapValue(X)"), "LevelMapValue(X)")
end)

prueba("parametro traduce lo que conoce y deja lo demás", function()
    igual(Efectos.parametro("DealDamage(1d4, Fire)"), "1~4 de daño de fuego")
    igual(Efectos.parametro("DealDamage(2d6,Slashing,Magical)"), "2~12 de daño cortante")
    igual(Efectos.parametro("DealDamage(1d6,Raro)"), "1~6 de daño")
    igual(Efectos.parametro("RegainHitPoints(2d4+2)"), "4~10 puntos de golpe")
    igual(Efectos.parametro("GainTemporaryHitPoints(5)"), "5 puntos de golpe temporales")
    igual(Efectos.parametro("Distance(3)"), "3 m")
    igual(Efectos.parametro("4"), "4")
    igual(Efectos.parametro("Otra(1)"), "Otra(1)")
end)

prueba("rellenar sustituye los huecos", function()
    igual(Efectos.rellenar("Tus ataques infligen [1] adicional.", "DealDamage(1d4, Fire)"),
        "Tus ataques infligen 1~4 de daño de fuego adicional.")
    igual(Efectos.rellenar("Lanzas [2] rayos. Cada rayo inflige [1].", "DealDamage(2d6,Fire);4"),
        "Lanzas 4 rayos. Cada rayo inflige 2~12 de daño de fuego.")
    igual(Efectos.rellenar("Falta [3].", "1;2"), "Falta [3].")
    igual(Efectos.rellenar("Sin huecos.", nil), "Sin huecos.")
    igual(Efectos.rellenar(nil, "1"), nil)
end)

prueba("boost: efectos conocidos", function()
    igual(Efectos.boost("WeaponEnchantment(1)"), "Arma +1")
    igual(Efectos.boost("AC(2)"), "Clase de armadura +2")
    igual(Efectos.boost("Ability(Strength,2)"), "Fuerza +2")
    igual(Efectos.boost("AbilityOverrideMinimum(Strength,19)"), "Fuerza sube a 19 si era menor")
    igual(Efectos.boost("Resistance(Fire,Resistant)"), "Resistencia al daño de fuego")
    igual(Efectos.boost("Resistance(Poison,Immune)"), "Inmunidad al daño de veneno")
    igual(Efectos.boost("Resistance(Slashing,Resistant)"), "Resistencia al daño cortante")
    igual(Efectos.boost("Advantage(Skill,Stealth)"), "Ventaja en Sigilo")
    igual(Efectos.boost("Disadvantage(Skill,Stealth)"), "Desventaja en Sigilo")
    igual(Efectos.boost("Skill(Perception,1)"), "Percepción +1")
    igual(Efectos.boost("WeaponDamage(1d4,Fire)"), "Daño adicional: 1~4 de fuego")
    igual(Efectos.boost("WeaponDamage(1d4,Raro)"), "Efecto: WeaponDamage(1d4,Raro)")
    igual(Efectos.boost("CannotBeDisarmed()"), "No te pueden desarmar")
end)

prueba("boost: conjuros, ocultos y desconocidos", function()
    local texto, conjuro = Efectos.boost("UnlockSpell(Projectile_MAG_ScorchingRay_3)")
    igual(texto, nil)
    igual(conjuro, "Projectile_MAG_ScorchingRay_3")
    texto, conjuro = Efectos.boost("WeaponProperty(Magical)")
    igual(texto, nil)
    igual(conjuro, nil)
    igual(Efectos.boost("Tagged(X)"), nil)
    igual(Efectos.boost("RollBonus(Attack,1)"), "Efecto: RollBonus(Attack,1)")
    igual(Efectos.boost("Resistance(Fire,Vulnerable)"), "Efecto: Resistance(Fire,Vulnerable)")
    igual(Efectos.boost("CosaSuelta"), "Efecto: CosaSuelta")
end)

prueba("boost: quita la condición y la avisa", function()
    igual(Efectos.boost("IF(not HasPassive('MediumArmorMaster', context.Source)):Disadvantage(Skill,Stealth)"),
        "Desventaja en Sigilo (con condiciones)")
    igual(Efectos.boost("IF(A(b)):IF(C()):AC(1)"), "Clase de armadura +1 (con condiciones)")
    igual(Efectos.boost("IF(A()):RollBonus(Attack,1)"), "Efecto: RollBonus(Attack,1)")
end)

prueba("boost: efectos sobre una característica", function()
    igual(Efectos.boost("Ability(Strength,-1)"), "Fuerza -1")
    igual(Efectos.boost("Ability(Wisdom,2,20)"), "Sabiduría +2")
    igual(Efectos.boost("RollBonus(SavingThrow,1,Wisdom)"), "Tiradas de salvación de Sabiduría +1")
    igual(Efectos.boost("RollBonus(SavingThrow,-1,Charisma)"), "Tiradas de salvación de Carisma -1")
    igual(Efectos.boost("RollBonus(RawAbility,1d4,Strength)"), "Pruebas de Fuerza +1d4")
    igual(Efectos.boost("Advantage(SavingThrow,Constitution)"), "Ventaja en tiradas de salvación de Constitución")
    igual(Efectos.boost("Disadvantage(SavingThrow,Dexterity)"), "Desventaja en tiradas de salvación de Destreza")
    igual(Efectos.boost("RollBonus(SavingThrow,1)"), "Efecto: RollBonus(SavingThrow,1)")
end)

local function lista(conjunto)
    local l = {}
    for _, c in ipairs(Efectos.CARACTERISTICAS) do
        if conjunto[c] then l[#l + 1] = c end
    end
    return table.concat(l, ",")
end

prueba("caracteristicas: las formas que usa el juego", function()
    igual(lista(Efectos.caracteristicas({ "Ability(Wisdom,2)" })), "Sabiduría")
    igual(lista(Efectos.caracteristicas({ "AbilityOverrideMinimum(Strength,19)" })), "Fuerza")
    igual(lista(Efectos.caracteristicas({ "RollBonus(SavingThrow,1,Constitution);RollBonus(RawAbility,1,Charisma)" })), "Constitución,Carisma")
    igual(lista(Efectos.caracteristicas({ "Advantage(SavingThrow, Dexterity)", "ProficiencyBonus(SavingThrow,Intelligence)" })), "Destreza,Inteligencia")
    igual(lista(Efectos.caracteristicas({ "Disadvantage(SavingThrow,Wisdom)" })), "Sabiduría")
    igual(#Efectos.CARACTERISTICAS, 6)
end)

prueba("caracteristicas: un requisito o un conjuro no cuentan", function()
    igual(lista(Efectos.caracteristicas({ "IF(Strength < 13):Disadvantage(AttackRoll)" })), "")
    igual(lista(Efectos.caracteristicas({ "IF(HasStrength(context.Source)):RollBonus(SavingThrow,1,Wisdom)" })), "Sabiduría")
    igual(lista(Efectos.caracteristicas({ "UnlockSpell(Target_X,,,,Wisdom)" })), "")
    igual(lista(Efectos.caracteristicas({ "Advantage(Skill,Stealth)", "RollBonus(Attack,1)", "RollBonus(SavingThrow,1)" })), "")
    igual(lista(Efectos.caracteristicas({ "Advantage(AttackRoll)", "WeaponEnchantment(1)", "", 5 })), "")
    igual(lista(Efectos.caracteristicas(nil)), "")
end)

prueba("lineas: los guantes de la captura", function()
    local l = Efectos.lineas({
        claseArmadura = 0,
        boosts = { "UnlockSpell(Projectile_MAG_ScorchingRay_3)", "" },
        pasivas = { "MAG_Fire_UnarmedAttack_Passive" },
    }, buscar, Catalogo.limpiarDescripcion)
    igual(#l, 2)
    igual(l[1], "Puños de fuego dracónico: Tus ataques sin armas infligen 1~4 de daño de fuego adicional.")
    igual(l[2], "Conjuro: Rayo abrasador. Lanzas 4 rayos de fuego. Cada rayo inflige 2~12 de daño de fuego.")
end)

prueba("lineas: un arma", function()
    local l = Efectos.lineas({
        dano = "1d8", tipoDano = "Slashing", versatil = "1d10",
        propiedades = { "Versatile", "Melee", "Dippable", "Magical", "Rara" },
        boosts = { "WeaponEnchantment(1);WeaponProperty(Magical)", "", "" },
        pasivas = { "WeaponMasterySap;", "", "" },
    }, buscar, Catalogo.limpiarDescripcion)
    igual(l[1], "Daño: 1~8 cortante (a dos manos: 1~10)")
    igual(l[2], "Propiedades: versátil, Rara")
    igual(l[3], "Arma +1")
    igual(l[4], "Maestria: Aturdir: Esa criatura tiene Desventaja a 3 m.")
    igual(#l, 4)
end)

prueba("lineas: armaduras y escudos", function()
    local l = Efectos.lineas({ claseArmadura = 15, caracteristicaCA = "Dexterity", topeCaracteristica = 2,
        boosts = { "IF(not HasPassive('MediumArmorMaster', context.Source)):Disadvantage(Skill,Stealth)" } }, buscar)
    igual(l[1], "Clase de armadura: 15 + Destreza (máx. 2)")
    igual(l[2], "Desventaja en Sigilo (con condiciones)")
    l = Efectos.lineas({ claseArmadura = 11, caracteristicaCA = "Dexterity", topeCaracteristica = 0 }, buscar)
    igual(l[1], "Clase de armadura: 11 + Destreza")
    l = Efectos.lineas({ claseArmadura = 14, caracteristicaCA = "None" }, buscar)
    igual(l[1], "Clase de armadura: 14")
    l = Efectos.lineas({ claseArmadura = 2, esEscudo = true }, buscar)
    igual(l[1], "Clase de armadura: +2")
end)

prueba("lineas: sin versátil, sin repetir y sin nombre", function()
    local l = Efectos.lineas({ dano = "1d4", tipoDano = "Piercing", versatil = "None",
        pasivas = { "PasivaSinNombre;PasivaDeRelleno;PasivaSinDescripcion;PasivaSinDescripcion", "NoExiste" },
        boosts = { "UnlockSpell(ConjuroDesconocido);UnlockSpell(ConjuroDesconocido)" } }, buscar)
    igual(l[1], "Daño: 1~4 perforante")
    igual(l[2], "Solo nombre")
    igual(l[3], "Conjuro: ConjuroDesconocido")
    igual(#l, 3)
end)

prueba("lineas: sin datos no falla", function()
    igual(#Efectos.lineas(nil, buscar), 0)
    igual(#Efectos.lineas({}, buscar), 0)
    igual(#Efectos.lineas({ dano = "", claseArmadura = "x", propiedades = { "Melee" } }, buscar), 0)
    igual(Efectos.lineas({ dano = "1d6", tipoDano = "Fire" }, buscar)[1], "Daño: 1~6 de fuego")
    igual(Efectos.lineas({ dano = "1d6", tipoDano = "Raro" }, buscar)[1], "Daño: 1~6")
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
