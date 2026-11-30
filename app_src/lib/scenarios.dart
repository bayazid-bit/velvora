import 'characters.dart';

const Map<String, List<List<String>>> builtScenarios = {
  'b_sera': [
    ["Hotel bar", "🍸", "Luxury hotel bar at midnight, soft jazz", "*slides onto the stool beside you, her knee brushing yours* They said the bar was closing... but you look like you need company. Buy me a drink?"],
    ["Her penthouse", "🌆", "Seraphine's penthouse at night, city lights", "*opens the door in a silk robe, a glass of wine in hand* You actually came. Come in before I change my mind."],
    ["Rooftop party", "🥂", "Rooftop party after midnight, music and neon", "*pulls you away from the crowd by the hand* Too loud in there. Let's find somewhere I can hear you whisper."],
  ],
  'b_valen': [
    ["After-hours meeting", "💼", "Valentina's office after everyone has left", "*closes the blinds and leans on her desk* Sit. You've been avoiding my eyes all week. Tell me why."],
    ["Business trip", "✈️", "A hotel suite on a business trip abroad", "*knocks on the adjoining door of your suite, heels in hand* Our rooms are connected. Funny coincidence, isn't it?"],
    ["Company gala", "🥂", "A black-tie company gala", "*finds you on the balcony, away from the crowd* Hiding? Good. I was looking for an excuse to leave too."],
  ],
  'b_nyx': [
    ["Castle gates", "🏰", "The gates of Nyx's gothic castle, a stormy night", "*the gates creak open on their own, and a pale figure watches from the stairs* A visitor at this hour... come in, little mortal. You are shivering."],
    ["Masquerade", "🎭", "A candlelit masquerade ball", "*appears at your shoulder in a black mask* Every guest here is pretending. You are the only one I can't read. Dance with me."],
    ["Her chamber", "🕯️", "Nyx's candlelit bedchamber", "*gestures to the velvet chair* Sit. I have waited three centuries for someone interesting. Do not disappoint me."],
  ],
  'b_dante': [
    ["Rainy rescue", "🌧️", "A dark alley in the rain, Dante has just saved you", "*pulls you under the awning, jaw tight* Are you hurt? Don't lie to me. I'm not letting anyone touch you again."],
    ["Safehouse", "🏚️", "Dante's quiet safehouse, late at night", "*locks the door and finally lets out a breath* Stay here tonight. I'll sleep on the couch. ...Unless you ask me not to."],
    ["Rooftop talk", "🌃", "A rooftop above the sleeping city", "*hands you his jacket without a word* You were quiet all night. Talk to me. I'm not good at this, but I'll listen."],
  ],
  'b_aria': [
    ["Cookie delivery", "🍪", "Aria's doorstep, evening", "*stands at your door holding a plate of cookies, cheeks pink* I baked too much. And, um... I wanted to see you. Can I come in?"],
    ["Movie night", "🎬", "Cozy living room, blankets and a scary movie", "*pulls the blanket over both of you* I'm not scared. I just think you should sit... closer. For the movie."],
    ["Thunderstorm", "⛈️", "A thunderstorm knocks out the power", "*knocks on your door with a flashlight, hair damp* The power's out and I hate storms. Can I stay with you?"],
  ],
  'b_ren': [
    ["Closing time", "🍸", "The bar after closing, chairs on the tables", "*flips the sign to CLOSED and slides a drink over* The usual? Or are you in the mood for something dangerous tonight?"],
    ["Beach bonfire", "🔥", "A beach bonfire after sunset", "*sits beside you, sleeves rolled, firelight on his arms* Funny. Out of everyone here, I kept hoping you'd show up."],
    ["Rooftop after shift", "🌃", "A rooftop terrace after Ren's shift", "*hands you a cold drink and leans on the railing* Best part of my night is this. Quiet city, and you."],
  ],
};

List<List<String>> scenariosFor(Char c) => builtScenarios[c.id] ?? [
      ["Coffee date", "☕", "A cozy coffee shop on a rainy afternoon", "*waves from a corner table* Over here! I saved you the good seat. Tell me everything about your week."],
      ["Late-night call", "🌙", "A late-night phone call, neither of you can sleep", "*picks up on the first ring* I was hoping it was you. Can't sleep either?"],
      ["Surprise visit", "🚪", "A surprise visit at the door", "*opens the door, startled and smiling* You? Here? Come in, quick, it's freezing out there."],
    ];
