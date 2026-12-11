import { readFileSync } from "node:fs"
import Sqlite from "better-sqlite3"
import { afterEach, describe, expect, it } from "vitest"

const migration = (name: string) =>
  readFileSync(new URL(`../../../web/migrations/${name}.sql`, import.meta.url), "utf8")

describe("unlimited free bot entitlement migration", () => {
  let sqlite: Sqlite.Database | undefined

  afterEach(() => sqlite?.close())

  it("updates only the free quota and preserves scoped create and activation guards", () => {
    sqlite = new Sqlite(":memory:")
    sqlite.exec(`
      CREATE TABLE "user" (
        id TEXT PRIMARY KEY,
        isBot INTEGER NOT NULL DEFAULT 0,
        ownerUserId TEXT,
        deletedAt TEXT,
        createdAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      );
      CREATE TABLE community_bot_binding (
        user_id TEXT PRIMARY KEY REFERENCES "user"(id),
        machine_id TEXT
      );
      INSERT INTO "user" (id) VALUES ('prior_owner');
      INSERT INTO "user" (id, isBot, ownerUserId) VALUES ('existing_bot', 1, 'prior_owner');
      INSERT INTO community_bot_binding (user_id, machine_id) VALUES ('existing_bot', 'machine');
    `)
    sqlite.exec(migration("0098_product_plan_bot_active"))
    sqlite.exec("INSERT INTO user (id) VALUES ('free_owner')")
    sqlite.exec(migration("0154_unlimited_free_bots"))

    expect(sqlite.prepare(`
      SELECT plan_id AS planId, value_json AS value
      FROM product_plan_entitlement WHERE entitlement_key = 'bots.max' ORDER BY plan_id
    `).all()).toEqual([
      { planId: "free", value: "null" },
      { planId: "house", value: "40" },
      { planId: "studio", value: "10" },
    ])
    expect(sqlite.prepare(`
      SELECT id, isBot, ownerUserId, deletedAt FROM "user" ORDER BY id
    `).all()).toContainEqual({ id: "existing_bot", isBot: 1, ownerUserId: "prior_owner", deletedAt: null })
    expect(sqlite.prepare("SELECT COUNT(*) AS n FROM community_bot_binding").get()).toEqual({ n: 1 })
    expect(sqlite.prepare("SELECT is_active FROM community_bot_binding WHERE user_id = 'existing_bot'").get())
      .toEqual({ is_active: 1 })

    for (let index = 0; index < 4; index++) {
      const id = `free_bot_${index}`
      sqlite.prepare('INSERT INTO "user" (id, isBot, ownerUserId) VALUES (?, 1, ?)').run(id, "free_owner")
      sqlite.prepare("INSERT INTO community_bot_binding (user_id, machine_id, is_active) VALUES (?, 'machine', 0)").run(id)
    }
    sqlite.prepare("UPDATE community_bot_binding SET is_active = 1 WHERE user_id = 'free_bot_0'").run()
    expect(sqlite.prepare("SELECT COUNT(*) AS n FROM community_bot_binding WHERE is_active = 1").get()).toEqual({ n: 2 })

    sqlite.prepare('INSERT INTO "user" (id) VALUES (?)').run("paid_owner")
    sqlite.prepare("INSERT INTO user_product_plan (user_id, plan_id) VALUES ('paid_owner', 'studio')").run()
    sqlite.prepare("UPDATE product_plan_entitlement SET value_json = '2' WHERE plan_id = 'studio' AND entitlement_key = 'bots.max'").run()
    for (const id of ["paid_bot_1", "paid_bot_2"]) {
      sqlite.prepare('INSERT INTO "user" (id, isBot, ownerUserId) VALUES (?, 1, ?)').run(id, "paid_owner")
      sqlite.prepare("INSERT INTO community_bot_binding (user_id, machine_id, is_active) VALUES (?, 'machine', 0)").run(id)
    }
    sqlite.prepare("UPDATE product_plan_entitlement SET value_json = '1' WHERE plan_id = 'studio' AND entitlement_key = 'bots.max'").run()
    sqlite.prepare("UPDATE community_bot_binding SET is_active = 1 WHERE user_id = 'paid_bot_1'").run()
    expect(() => sqlite.prepare("UPDATE community_bot_binding SET is_active = 1 WHERE user_id = 'paid_bot_2'").run())
      .toThrow("BOT_ENTITLEMENT_LIMIT_REACHED")
    expect(sqlite.prepare("SELECT is_active FROM community_bot_binding WHERE user_id = 'paid_bot_2'").get()).toEqual({ is_active: 0 })

    sqlite.prepare("UPDATE product_plan_entitlement SET value_json = '\"invalid\"' WHERE plan_id = 'studio' AND entitlement_key = 'bots.max'").run()
    expect(() => sqlite.prepare("UPDATE community_bot_binding SET is_active = 1 WHERE user_id = 'paid_bot_2'").run())
      .toThrow("BOT_ENTITLEMENT_LIMIT_REACHED")
    sqlite.prepare("DELETE FROM product_plan_entitlement WHERE plan_id = 'studio' AND entitlement_key = 'bots.max'").run()
    expect(() => sqlite.prepare('INSERT INTO "user" (id, isBot, ownerUserId) VALUES (?, 1, ?)').run("missing_quota_bot", "paid_owner"))
      .toThrow("BOT_ENTITLEMENT_LIMIT_REACHED")
  })
})
