(() => {
  const g = Hex.dispatch({ op: "save" }).game;
  Object.assign(g, {
    winner: null,
    lossReason: null,
    phase: "post",
    active: 0,
    stack: [],
    tasks: [],
    choice: null,
  });
  g.players[0].exposure = 2;
  hexExecute(g, {
    kind: "play",
    owner: 0,
    card: { id: "LT-006", uid: "rescued", owner: 0, originalOwner: 0, spent: {} },
    option: { slot: 0 },
  });
  hexPump(g);
})();
