--!nonstrict
-- HorizonUI catalog renderers, registered after render/basic (horizon/a2ui/API.md,
-- "Writing a component renderer"). Each file registers its components; keep one
-- labelled line per file.

-- Structure (PropertyGrid, Timeline, Tree, ResourceTable, DataGrid, ProgressSteps, Accordion, Stepper)
require("@self/structure")
-- Controls (Tray, IconButton, ButtonGroup, SegmentedControl, Link, FormField, TextArea, NumberField, RadioGroup,
-- Switch, Select, TagInput, FileDrop)
require("@self/controls")
-- Display (Badge, Tag, ResourceChip, Avatar, AvatarStack, StatusPill, DeltaPill, Stat, Sparkline, ProgressBar,
-- InlineAlert, Banner, EmptyState, ErrorCard)
require("@self/display")
-- Agents (Markdown, CodeBlock, ToolRun, PlanChecklist, PermissionPrompt, DiffReview, DecisionCard, AgentStatus,
-- TokenUsage, WorkflowGraph, InsightCarousel, Blueprint, Question, ReviewFinding)
require("@self/agents")

return true
