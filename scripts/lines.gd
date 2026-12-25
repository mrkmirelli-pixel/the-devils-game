extends Node
## Dialogue banks ported from lines.js and the season remarks in game4.js. No exclamation marks.
const ARC := {"analytical":"honest","deceptive":"schemer","aggressive":"aggressive","erratic":"aggressive","cautious":"cautious"}
const AL := {"honest":"Straight shooter","schemer":"Schemer","aggressive":"Aggressive","cautious":"Cautious"}
const TR := {"honest":{"th":0.56,"brk":2,"gr":0.06,"cl":"honest"},"schemer":{"th":0.5,"brk":0.6,"gr":0.1,"cl":"bluffer"},"aggressive":{"th":0.4,"brk":0.9,"gr":0.14,"cl":"hawk"},"cautious":{"th":0.7,"brk":2,"gr":0.05,"cl":"smart"}}
const L := {
 "lie": {
  "honest": [
   "Hm. Yes. That is what my clue says, more or less.",
   "Well. I would say it is true. Probably.",
   "Hm. I read it twice. It should hold.",
   "Right. Yes. Take it as it stands."
  ],
  "schemer": [
   "I would stake my Pieces on it, and I do not stake lightly.",
   "Write it down. You will thank me at the final answer.",
   "I am giving you that one for free. Use it.",
   "Between us, that is the cleanest clue on the table."
  ],
  "aggressive": [
   "Anyone who doubts that is welcome to waste a token.",
   "Go on, accuse me. I dare you to spend it.",
   "Challenge it and lose two points. Your choice.",
   "That is solid. Spend your token elsewhere."
  ],
  "cautious": [
   "I worked it through twice and it holds, it really does.",
   "I checked it against both clues, so it should be safe, I think it is safe.",
   "It holds. I went over it again just now, it holds.",
   "I was careful with this one, very careful."
  ]
 },
 "tru": {
  "honest": [
   "My clue says it plainly.",
   "Straight from my clue.",
   "That is exactly what I hold.",
   "Plain fact from my card."
  ],
  "schemer": [
   "Take it or leave it.",
   "Believe what you like.",
   "Decide for yourselves.",
   "Make of it what you will."
  ],
  "aggressive": [
   "Check it if you like.",
   "True. Next.",
   "Accuse me if you want to bleed points.",
   "There it is."
  ],
  "cautious": [
   "I am fairly sure of this one.",
   "I think this is right.",
   "As far as I can tell, it holds.",
   "I believe it."
  ]
 },
 "caught": {
  "honest": [
   "Fair. I deserved that.",
   "You caught me. It will not happen again.",
   "That was a mistake. My mistake.",
   "Noted. I will not try that twice."
  ],
  "schemer": [
   "Well read. I will remember who read it.",
   "A good catch. Enjoy it.",
   "Clever. Keep an eye on your back, {t}.",
   "Interesting. You will not see the next one."
  ],
  "aggressive": [
   "Lucky token, {t}.",
   "Fine. I am coming for you next round, {t}.",
   "Enjoy the two points. They will cost you.",
   "You will regret that, {t}."
  ],
  "cautious": [
   "I should have played it safe.",
   "That is what I get for trying.",
   "I knew it was too risky.",
   "Back to the truth for me."
  ]
 },
 "wrong": {
  "honest": [
   "I told the truth, {t}. Remember that.",
   "You doubted the one honest player at this table.",
   "I do not lie often, {t}. Now you know.",
   "That cost you, and it cost my trust."
  ],
  "schemer": [
   "Thank you for the points, {t}.",
   "I will remember you spent that on me.",
   "A token well wasted, {t}.",
   "How generous of you, {t}."
  ],
  "aggressive": [
   "Wrong, {t}. Pay up.",
   "Two points from you. Do it again.",
   "Accuse me again, {t}. Please.",
   "You picked the wrong fight."
  ],
  "cautious": [
   "I was telling the truth, {t}. That hurts.",
   "Why me, {t}?",
   "I did nothing to you, {t}.",
   "I will be careful around you now."
  ]
 },
 "betray": {
  "honest": [
   "I am sorry, {t}. The evidence was too strong.",
   "I had to. It was clearly false.",
   "It was not personal, {t}.",
   "The numbers left me no choice."
  ],
  "schemer": [
   "Deals are for people who need them, {t}.",
   "Nothing personal, {t}. Mostly.",
   "You trusted me. That was your move.",
   "A pact is a promise, and promises are cheap."
  ],
  "aggressive": [
   "I saw two points and took them.",
   "The pact was over the moment you lied, {t}.",
   "Points first, friends later.",
   "You would have done the same."
  ],
  "cautious": [
   "I am sorry, I could not leave it.",
   "It was too obvious to ignore, {t}.",
   "Please understand, {t}.",
   "I had no choice."
  ]
 },
 "betrayed": {
  "honest": [
   "You gave me your word, {t}.",
   "I will not forget that, {t}.",
   "So that is what your word is worth.",
   "I trusted you, {t}. Not again."
  ],
  "schemer": [
   "Noted, {t}. Very carefully noted.",
   "You played me. I will play you back.",
   "A bold move, {t}. A costly one too.",
   "Remember this day, {t}."
  ],
  "aggressive": [
   "You are done, {t}.",
   "That is war, {t}.",
   "I am coming for you, {t}.",
   "You just made an enemy."
  ],
  "cautious": [
   "I should have known, {t}.",
   "That hurts more than the points.",
   "I will not make that mistake twice.",
   "I trusted you, {t}."
  ]
 },
 "propose": {
  "honest": [
   "{t}, a simple deal: we do not accuse each other this round.",
   "{t}, I prefer a clean game. We leave each other alone this round. Agreed?",
   "{t}, let us keep our tokens off each other. Fair?"
  ],
  "schemer": [
   "{t}, you and I are the smart ones here. A quiet pact: no accusations between us.",
   "{t}, let us help each other. Neither of us touches the other.",
   "{t}, a private arrangement. We aim our tokens elsewhere."
  ],
  "aggressive": [
   "{t}, stay off my statement and I stay off yours.",
   "{t}, the others are easier targets. Pact?",
   "{t}, deal: we hit everyone else."
  ],
  "cautious": [
   "{t}, could we agree not to accuse each other? It would help me.",
   "{t}, a small safety net: no accusations between us?",
   "{t}, I would sleep better with a pact between us."
  ]
 },
 "yes": {
  "honest": [
   "Agreed. My word is good.",
   "Done. I keep my word.",
   "Good. We have a deal.",
   "Deal. Shake on it.",
   "Yes. You can count on me."
  ],
  "schemer": [
   "Lovely. We will do well together.",
   "Perfect. Leave it to me.",
   "A pleasure doing business.",
   "Wonderful. I knew you were clever.",
   "Yes. Our little secret."
  ],
  "aggressive": [
   "Good. Now let us take the rest apart.",
   "Done. Do not cross me.",
   "Deal. Stay out of my way.",
   "Fine. You are useful.",
   "Deal. Break it and you are next."
  ],
  "cautious": [
   "Thank you. That helps.",
   "Good. I feel better.",
   "Thank you, truly.",
   "Oh, good. I was hoping you would say yes.",
   "Yes. Thank you, Mark."
  ]
 },
 "no": {
  "honest": [
   "Understood. No hard feelings.",
   "Fair enough.",
   "Your call."
  ],
  "schemer": [
   "Pity. I will remember you said no.",
   "Your loss.",
   "I see how it is."
  ],
  "aggressive": [
   "Then watch your statement.",
   "Fine. You are a target now.",
   "Bad choice."
  ],
  "cautious": [
   "Oh. All right.",
   "I understand. I think.",
   "That worries me."
  ]
 },
 "cyes": {
  "honest": [
   "That is fair. Here it is.",
   "All right, fair terms."
  ],
  "schemer": [
   "Expensive, but fine.",
   "You drive a hard bargain. Fine."
  ],
  "aggressive": [
   "Fine. Do not make me regret it.",
   "Take it. Now we are square."
  ],
  "cautious": [
   "If that is what it takes, yes.",
   "All right, yes."
  ]
 },
 "cno": {
  "honest": [
   "That is too much. Forget it.",
   "No, that is not fair."
  ],
  "schemer": [
   "Too greedy, {t}.",
   "Not at that price."
  ],
  "aggressive": [
   "No chance.",
   "Push your luck elsewhere."
  ],
  "cautious": [
   "I cannot afford that.",
   "No, sorry, that is too much."
  ]
 },
 "survive": {
  "honest": [
   "I am not proud of that one.",
   "It worked. I will not make a habit of it."
  ],
  "schemer": [
   "Nobody saw it. Nobody ever does.",
   "The perfect lie, as advertised.",
   "You all believed every word."
  ],
  "aggressive": [
   "Not one of you had the nerve.",
   "Too scared to call it."
  ],
  "cautious": [
   "I cannot believe that worked.",
   "My hands were shaking."
  ]
 }
}
const RM := {
 "ret": [
  "I came back from exile, {x}. I remember who put me there.",
  "{x}, you should have finished the job.",
  "The Exile Area taught me patience, {x}. You will see."
 ],
 "betrayed": [
  "{x} broke our pact on day {d}. I have a long memory.",
  "Day {d}. {x} smiled at me and then accused me. I have not forgotten.",
  "Ask {x} what a promise is worth. I already know."
 ],
 "betrayer": [
  "People still whisper about day {d} and {x}. Let them.",
  "{x} should have read the room on day {d}.",
  "What happened with {x} on day {d} was business."
 ],
 "won": [
  "First place in {m}. I would like to repeat that.",
  "{m} went my way. Watch me do it again.",
  "I topped {m}. Try to keep up."
 ],
 "lost": [
  "Last place in {m}. That will not happen twice.",
  "{m} was a bad night. Tonight is different.",
  "I am still counting what {m} cost me."
 ],
 "elim": [
  "{x} is gone. Any of us could be next.",
  "The cage took {x}. Remember that before you get comfortable.",
  "One less voice at this table since {x} left."
 ],
 "grudge": [
  "I am watching you, Mark. Day {d} is not forgotten.",
  "Mark, I keep score. You are on my list.",
  "Careful, Mark. Trust is spent once."
 ],
 "ally": [
  "Mark and I understand each other. Same terms as before.",
  "Good to see you, Mark. We stand together.",
  "We keep each other out of the cage, Mark. That is the deal.",
  "I told the others we are solid. Do not make me a liar.",
  "Still with you, Mark. Still counting on you.",
  "Our pact holds. I checked twice."
 ],
 "idle": {
  "honest": [
   "Let us keep this clean tonight.",
   "I will say what I know and nothing more.",
   "Facts first. Then we talk."
  ],
  "schemer": [
   "Everyone has a price. I am still deciding mine.",
   "Smile at everyone. Trust no one.",
   "Tonight should be interesting."
  ],
  "aggressive": [
   "I am not here to make friends.",
   "Whoever crosses me tonight pays for it.",
   "Let us get on with it."
  ],
  "cautious": [
   "I just want to make it past sundown.",
   "Slow and careful, that is my plan.",
   "I will keep my head down tonight."
  ]
 }
}
