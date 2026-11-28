let n = 0;
const h = document.getElementById("count");
document.getElementById("inc").addEventListener("click", () => { n += 1; h.textContent = `${n} click${n === 1 ? "" : "s"}`; });
