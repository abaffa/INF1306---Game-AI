extends RefCounted
class_name HFSMTypes

enum Macro { IDLE, ENGAGE, SEARCH, SURVIVAL }

# subestados por macro (mantém simples e extensível)
enum IdleSub { PATROL }
enum EngageSub { CHASE, ATTACK }
enum SearchSub { INVESTIGATE }
enum SurvivalSub { FLEE }
