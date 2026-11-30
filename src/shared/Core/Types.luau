--!strict
-- Tipos compartilhados pelas regras do jogo.

export type CardInstance = { uid: number, id: string, upgraded: boolean }

export type StatusId = "Weak" | "Vulnerable" | "Burn"

export type Effect = {
	kind: "Damage" | "Block" | "Heal" | "Draw" | "Energy" | "Status",
	amount: number,
	hits: number?,
	status: StatusId?,
	to: "Target" | "Self" | "AllEnemies" | "AllAllies",
}

export type CardDef = {
	id: string,
	name: string,
	cost: number,
	kind: "Attack" | "Skill",
	target: "Enemy" | "Ally" | "None",
	rarity: "Starter" | "Common" | "Uncommon" | "Rare" | "Legendary",
	effects: { Effect },
	text: string,
	coop: boolean?, -- carta de grupo: só aparece no multiplayer
}

export type Intent =
	{ kind: "Attack", amount: number, hits: number }
	| { kind: "Block", amount: number }
	| { kind: "Debuff", status: "Weak" | "Vulnerable", amount: number }

export type EnemyDef = { id: string, name: string, hp: number, pattern: { Intent } }

export type RelicDef = { id: string, name: string, text: string }

export type RunPlayer = {
	id: number,
	name: string,
	hp: number,
	maxHp: number,
	gold: number,
	deck: { CardInstance },
	relics: { string },
	legendaries: { string },
}

return {}
