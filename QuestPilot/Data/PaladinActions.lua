local _,Q=...
-- Reviewed against QuestieDB 1.1.11 Forever. Exact IDs, not inferred map pins.
-- Single event/spell goals may have localized text unlike the creature's name.
Q.PaladinActions={
    [1783]={npcs={6177},item=6866,action="resurrect"},
    [1786]={npcs={6172},item=6866,action="resurrect"},
    [94438]={npcs={257663},finisher=257663,item=6866,action="resurrect"},
    [90902]={npcs={259377},count=5,action="heal"},
    [79963]={npcs={217996},finisher=217996,action="heal"},
    [91208]={npcs={246143},action="interact"},
    [91209]={npcs={246152},action="interact"},
    [91294]={npcs={246389,246393,246394,246378},action="interact"},
    [79940]={npcs={5492},action="interact"},
    [79945]={npcs={5492},action="interact"},
    [79970]={npcs={218160},action="interact"},
    [81764]={npcs={221575},action="interact"},
    [81765]={npcs={221575},action="interact"},
    [95034]={npcs={259620},action="interact"},
    [93030]={npcs={276110},finisher=276110,action="interact"},
    [1651]={npcs={6182},finisher=6182,action="protect"},
    [96204]={npcs={248755},action="protect"},
    [1806]={npcs={6181},finisher=6181,action="watch"},
    [95125]={npcs={3539},action="watch"},
    [84414]={npcs={228935},action="watch"},
}
Q.PaladinActionText={
    resurrect={ru="Воскреси указанного NPC предметом «Знак Жизни» (Symbol of Life), затем поговори с ним.",
        en="Use the Symbol of Life on the indicated NPC to resurrect them, then speak with them."},
    heal={ru="Исцели указанного NPC заклинанием лечения. Следи за счётчиком в журнале задания.",
        en="Heal the indicated NPC with a healing spell. Follow the objective counter in your quest log."},
    interact={ru="Поговори с указанными NPC и выбери нужные реплики по заданию.",
        en="Speak with the indicated NPCs and choose the quest's dialogue options."},
    protect={ru="Сопровождай и защищай указанного NPC до завершения события.",
        en="Accompany and protect the indicated NPC until the event is complete."},
    watch={ru="Поговори с указанным NPC, если это нужно для начала события, и дождись его завершения.",
        en="Speak with the indicated NPC if needed to start the event, then wait for it to finish."},
}
