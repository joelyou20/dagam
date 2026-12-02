(() => {
  let n = 0;
  while (Hex.dispatch({ op: "view" }).state.winner === null && n++ < 1000) {
    const g = Hex.dispatch({ op: "save" }).game;
    const side = g.choice?.player ?? g.stack.at(-1)?.priority ?? g.active;
    if (!hexAscendedStep(g, side)) throw Error("no legal move");
  }
  return JSON.stringify({ steps: n, winner: Hex.dispatch({ op: "view" }).state.winner });
})();
