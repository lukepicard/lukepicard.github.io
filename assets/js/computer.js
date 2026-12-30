/* Easter egg: a ogni clic sul computer della home parte il gioco successivo.
   Un gioco nascosto non è animato, quindi quando ricompare riparte da capo. */
(function () {
  var computer = document.querySelector("svg.art");
  if (!computer) return;

  var giochi = computer.querySelectorAll(".gioco");
  var attuale = 0;

  computer.addEventListener("click", function () {
    giochi[attuale].setAttribute("display", "none");
    attuale = (attuale + 1) % giochi.length;
    giochi[attuale].removeAttribute("display");
  });
})();
