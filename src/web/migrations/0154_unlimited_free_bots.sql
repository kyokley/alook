UPDATE product_plan_entitlement
SET value_json = 'null', updated_at = datetime('now')
WHERE plan_id = 'free' AND entitlement_key = 'bots.max';

DROP TRIGGER enforce_owned_bot_entitlement_before_insert;
DROP TRIGGER enforce_active_bot_entitlement_before_update;

CREATE TRIGGER enforce_owned_bot_entitlement_before_insert
BEFORE INSERT ON "user"
WHEN NEW.isBot = 1 AND (
  SELECT COUNT(*)
  FROM "user" existing
  WHERE existing.ownerUserId = NEW.ownerUserId
    AND existing.isBot = 1
    AND existing.deletedAt IS NULL
) >= COALESCE((
  SELECT CAST(e.value_json AS INTEGER)
  FROM product_plan_entitlement e
  INNER JOIN product_plan p ON p.id = e.plan_id AND p.is_active = 1
  LEFT JOIN user_product_plan up ON up.user_id = NEW.ownerUserId
  WHERE e.entitlement_key = 'bots.max'
    AND json_type(e.value_json) = 'integer'
    AND CAST(e.value_json AS INTEGER) >= 0
    AND p.id = COALESCE(
      up.plan_id,
      (SELECT id FROM product_plan WHERE is_default = 1 AND is_active = 1 LIMIT 1)
    )
  LIMIT 1
), 0)
AND NOT COALESCE((
  SELECT json_type(e.value_json) = 'null'
  FROM product_plan_entitlement e
  INNER JOIN product_plan p ON p.id = e.plan_id AND p.is_active = 1
  LEFT JOIN user_product_plan up ON up.user_id = NEW.ownerUserId
  WHERE e.entitlement_key = 'bots.max'
    AND p.id = COALESCE(
      up.plan_id,
      (SELECT id FROM product_plan WHERE is_default = 1 AND is_active = 1 LIMIT 1)
    )
  LIMIT 1
), 0)
BEGIN
  SELECT RAISE(ABORT, 'BOT_ENTITLEMENT_LIMIT_REACHED');
END;

CREATE TRIGGER enforce_active_bot_entitlement_before_update
BEFORE UPDATE OF is_active ON community_bot_binding
WHEN NEW.is_active = 1 AND OLD.is_active = 0 AND (
  SELECT COUNT(*)
  FROM community_bot_binding active_binding
  INNER JOIN "user" active_bot ON active_bot.id = active_binding.user_id
  WHERE active_bot.ownerUserId = (
    SELECT ownerUserId FROM "user" WHERE id = NEW.user_id
  )
    AND active_bot.isBot = 1
    AND active_bot.deletedAt IS NULL
    AND active_binding.is_active = 1
) >= COALESCE((
  SELECT CAST(e.value_json AS INTEGER)
  FROM product_plan_entitlement e
  INNER JOIN product_plan p ON p.id = e.plan_id AND p.is_active = 1
  LEFT JOIN user_product_plan up ON up.user_id = (
    SELECT ownerUserId FROM "user" WHERE id = NEW.user_id
  )
  WHERE e.entitlement_key = 'bots.max'
    AND json_type(e.value_json) = 'integer'
    AND CAST(e.value_json AS INTEGER) >= 0
    AND p.id = COALESCE(
      up.plan_id,
      (SELECT id FROM product_plan WHERE is_default = 1 AND is_active = 1 LIMIT 1)
    )
  LIMIT 1
), 0)
AND NOT COALESCE((
  SELECT json_type(e.value_json) = 'null'
  FROM product_plan_entitlement e
  INNER JOIN product_plan p ON p.id = e.plan_id AND p.is_active = 1
  LEFT JOIN user_product_plan up ON up.user_id = (
    SELECT ownerUserId FROM "user" WHERE id = NEW.user_id
  )
  WHERE e.entitlement_key = 'bots.max'
    AND p.id = COALESCE(
      up.plan_id,
      (SELECT id FROM product_plan WHERE is_default = 1 AND is_active = 1 LIMIT 1)
    )
  LIMIT 1
), 0)
BEGIN
  SELECT RAISE(ABORT, 'BOT_ENTITLEMENT_LIMIT_REACHED');
END;
