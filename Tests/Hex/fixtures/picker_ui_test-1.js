(() => {
  const g = Hex.dispatch({ op: "save" }).game;
  Object.assign(g, {
    phase: "pre",
    turn: 1,
    active: 0,
    coin: null,
    tasks: [],
    stack: [],
    choice: null,
  });
  for (const p of g.players)
    Object.assign(p, {
      hand: [],
      board: Array(6).fill(null),
      artifacts: [null, null],
      discard: [],
    });
  let n = 0;
  const card = (id) => ({ id, uid: "pick-" + ++n, owner: 0, originalOwner: 0, spent: {} });
  g.players[0].deck = Array.from({ length: 18 }, () => card("LT-001"));
  g.players[0].hand = [card("SA-028")];
})();
