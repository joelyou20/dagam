(() => {
  const g = Hex.dispatch({ op: "save" }).game;
  Object.assign(g, {
    active: 0,
    turn: 5,
    phase: "post",
    coin: null,
    stack: [],
    tasks: [],
    choice: null,
  });
  for (const p of g.players)
    Object.assign(p, {
      hand: [],
      board: Array(6).fill(null),
      artifacts: [null, null],
      planes: Array.from({ length: 6 }, () => hexPlane(["Earth"], 0)),
      power: [],
      exposure: 0,
      losses: 0,
    });
  hexExecute(g, {
    kind: "play",
    owner: 1,
    card: { id: "LT-006", uid: "enemy", owner: 1, originalOwner: 1, spent: {} },
    option: { slot: 0 },
  });
  hexPump(g);
  g.players[0].exposure = 2;
  g.players[0].losses = 1;
  g.players[1].exposure = 1;
})();
