"use strict";
/* Stable extension boundary. Packs register named middleware; only this module
 * binds the core entry points. Priority, not import order, determines composition. */
const HexRuleHooks = (() => {
  const core = {
    hexActiveOptions,
    hexAffect,
    hexArcanaBotScore,
    hexArcanaCast,
    hexArcanaOptions,
    hexArcanaSpell,
    hexAscendedView,
    hexBotChoiceScore,
    hexDamageBatch,
    hexDeathTriggers,
    hexDeaths,
    hexDraw,
    hexElderCanHit,
    hexElderKeyword,
    hexElderPre,
    hexEntry,
    hexExecuteTask,
    hexLegalTargets,
    hexPlaneCombat,
    hexPlayOptions,
    hexReady,
    hexRefresh,
    hexResetInstance,
    hexReturn,
    hexStartEffect,
    hexStats,
    hexStun,
    hexSwap,
    hexTypeLabel,
    dispatch: Hex.dispatch,
    gearCapacity: () => 0,
  };
  const handlers = new Map();
  const pipelines = new Map();
  function register(pack, hook, priority, handler) {
    if (!Object.hasOwn(core, hook) || typeof handler !== "function" || !Number.isFinite(priority))
      throw Error("Invalid rule hook: " + pack + "/" + hook);
    const entries = handlers.get(hook) || [];
    if (entries.some((entry) => entry.pack === pack))
      throw Error("Duplicate rule hook: " + pack + "/" + hook);
    entries.push({ pack, priority, handler });
    entries.sort((a, b) => a.priority - b.priority || a.pack.localeCompare(b.pack));
    handlers.set(hook, entries);
    pipelines.delete(hook);
  }
  function invoke(hook, args) {
    if (!Object.hasOwn(core, hook)) throw Error("Unknown rule hook: " + hook);
    if (!pipelines.has(hook)) {
      let pipeline = core[hook];
      for (const entry of handlers.get(hook) || []) {
        const next = pipeline;
        pipeline = (...values) => entry.handler(next, ...values);
      }
      pipelines.set(hook, pipeline);
    }
    return pipelines.get(hook)(...args);
  }
  function describe(hook) {
    return (handlers.get(hook) || []).map(({ pack, priority }) => ({ pack, priority }));
  }
  return { register, invoke, describe };
})();

hexActiveOptions = (...args) => HexRuleHooks.invoke("hexActiveOptions", args);
hexAffect = (...args) => HexRuleHooks.invoke("hexAffect", args);
hexArcanaBotScore = (...args) => HexRuleHooks.invoke("hexArcanaBotScore", args);
hexArcanaCast = (...args) => HexRuleHooks.invoke("hexArcanaCast", args);
hexArcanaOptions = (...args) => HexRuleHooks.invoke("hexArcanaOptions", args);
hexArcanaSpell = (...args) => HexRuleHooks.invoke("hexArcanaSpell", args);
hexAscendedView = (...args) => HexRuleHooks.invoke("hexAscendedView", args);
hexBotChoiceScore = (...args) => HexRuleHooks.invoke("hexBotChoiceScore", args);
hexDamageBatch = (...args) => HexRuleHooks.invoke("hexDamageBatch", args);
hexDeathTriggers = (...args) => HexRuleHooks.invoke("hexDeathTriggers", args);
hexDeaths = (...args) => HexRuleHooks.invoke("hexDeaths", args);
hexDraw = (...args) => HexRuleHooks.invoke("hexDraw", args);
hexElderCanHit = (...args) => HexRuleHooks.invoke("hexElderCanHit", args);
hexElderKeyword = (...args) => HexRuleHooks.invoke("hexElderKeyword", args);
hexElderPre = (...args) => HexRuleHooks.invoke("hexElderPre", args);
hexEntry = (...args) => HexRuleHooks.invoke("hexEntry", args);
hexExecuteTask = (...args) => HexRuleHooks.invoke("hexExecuteTask", args);
hexLegalTargets = (...args) => HexRuleHooks.invoke("hexLegalTargets", args);
hexPlaneCombat = (...args) => HexRuleHooks.invoke("hexPlaneCombat", args);
hexPlayOptions = (...args) => HexRuleHooks.invoke("hexPlayOptions", args);
hexReady = (...args) => HexRuleHooks.invoke("hexReady", args);
hexRefresh = (...args) => HexRuleHooks.invoke("hexRefresh", args);
hexResetInstance = (...args) => HexRuleHooks.invoke("hexResetInstance", args);
hexReturn = (...args) => HexRuleHooks.invoke("hexReturn", args);
hexStartEffect = (...args) => HexRuleHooks.invoke("hexStartEffect", args);
hexStats = (...args) => HexRuleHooks.invoke("hexStats", args);
hexStun = (...args) => HexRuleHooks.invoke("hexStun", args);
hexSwap = (...args) => HexRuleHooks.invoke("hexSwap", args);
hexTypeLabel = (...args) => HexRuleHooks.invoke("hexTypeLabel", args);
Hex.dispatch = (...args) => HexRuleHooks.invoke("dispatch", args);
