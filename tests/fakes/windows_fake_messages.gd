class_name WindowsFakeMessages
extends MessageLog
## The message log of the windows tests (M14): the real MessageLog (M13), so the Messages window is tested against its
## real neighbour: the 500-line cap (the oldest line drops first), merging an identical line of the same tone among the
## last three as " ×N" (UI_DESIGN 8.5 rule 6), the chronological rounds, and the line_added / line_merged / cleared
## signals the window follows. Kept as its own class so the windows tests read the same as before.
