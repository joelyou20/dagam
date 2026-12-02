(() => {
  const g = Hex.dispatch({ op: "save" }).game;
  const c = { id: "LT-006", uid: "revive-picker", owner: 0, originalOwner: 0, spent: {} };
  g.players[0].discard = [c];
  hexElderReanimate(g, 0, [c], "raise");
})();
