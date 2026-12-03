module pluginsdk

import sdkhost

pub fn (mut c Component[T]) render_view(view &string, viewport &MaybeViewport, client &sdkhost.Client, invocation &sdkhost.InvocationRef) !View {
	c.begin(.views)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	converted := MaybeViewport{
		value: if v := viewport.value {
			Viewport{ first_row: v.first_row, rows: v.rows }
		} else {
			none
		}
	}
	result := c.instance[0].render(view, &converted, &ctx) or { return export_error(err) }
	return view_out(&result)
}

pub fn (mut c Component[T]) view_event(view &string, event &ViewEvent, client &sdkhost.Client, invocation &sdkhost.InvocationRef) ! {
	c.begin(.views)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	converted := view_event_in(event)
	c.instance[0].handle(view, converted, &ctx) or { return export_error(err) }
}

pub fn (mut c Component[T]) run_anything_suggest(project &string, prefix &string, text &string) []RunAnythingItem {
	c.begin(.run_anything)
	defer { c.finish() }
	result := c.instance[0].suggest(project, prefix, text)
	return result.clone()
}

pub fn (mut c Component[T]) run_anything_run(project &string, prefix &string, line &string) bool {
	c.begin(.run_anything)
	defer { c.finish() }
	return c.instance[0].run(project, prefix, line)
}

pub fn (mut c Component[T]) run_configuration_complete(project &string, config &string, field &string, text &string, caret u32) []RunConfigurationCompletionItem {
	c.begin(.run_configuration_completion)
	defer { c.finish() }
	result := c.instance[0].complete(project, config, field, text, caret)
	return result.clone()
}

pub fn (mut c Component[T]) validate_run_target(project &string, target &string, launch &RunTargetLaunch) ! {
	c.begin(.run_target_validation)
	defer { c.finish() }
	converted := RunTargetLaunch{
		operation: match launch.operation {
			.run { RunTargetOperation.run }
			.test { RunTargetOperation.test }
		}
		program:   launch.program.clone()
		cwd:       launch.cwd.clone()
	}
	// This protocol returns a plain rejection string, not a plugin Error.
	c.instance[0].validate(project, target, &converted) or { return error(err.msg()) }
}

pub fn (mut c Component[T]) configurations(project &string) []RunConfiguration {
	c.begin(.run_configurations)
	defer { c.finish() }
	result := c.instance[0].run_configurations(project)
	return result.clone()
}

pub fn (mut c Component[T]) launch_configurations(project &string) []WireLaunchConfiguration {
	c.begin(.launch_configurations)
	defer { c.finish() }
	result := c.instance[0].launch_configurations(project)
	mut output := []WireLaunchConfiguration{cap: result.len}
	for launch in result { output << launch_out(&launch) }
	return output
}

pub fn (mut c Component[T]) execution_configurations(project &string) []WireExecutionConfiguration {
	c.begin(.execution_configurations)
	defer { c.finish() }
	result := c.instance[0].execution_configurations(project)
	mut output := []WireExecutionConfiguration{cap: result.len}
	for execution in result { output << execution_out(&execution) }
	return output
}

pub fn (mut c Component[T]) select_tests(config &string, tests &[][]string) sdkhost.MaybeStrings {
	c.begin(.test_results)
	defer { c.finish() }
	result := c.instance[0].select_tests(config, tests)
	return result.clone()
}

pub fn (mut c Component[T]) test_results(config &string, chunk &string) []TestEvent {
	c.begin(.test_results)
	defer { c.finish() }
	result := c.instance[0].parse(config, chunk)
	mut output := []TestEvent{cap: result.len}
	for event in result { output << test_event_out(&event) }
	return output
}

pub fn (mut c Component[T]) search(category &string, query &string, limit u32, client &sdkhost.Client, invocation &sdkhost.InvocationRef) !SearchPage {
	c.begin(.search)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	result := c.instance[0].search(category, query, limit, &ctx) or { return export_error(err) }
	return search_page_out(&result)
}

pub fn (mut c Component[T]) endpoints(client &sdkhost.Client, invocation &sdkhost.InvocationRef) ![]Endpoint {
	c.begin(.endpoints)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	result := c.instance[0].endpoints(&ctx) or { return export_error(err) }
	mut output := []Endpoint{cap: result.len}
	for e in result {
		output << Endpoint{
			method:    if v := e.method { v.clone() } else { none }
			path:      e.path.clone()
			framework: e.framework.clone()
			handler:   if v := e.handler {
				v.clone()
			} else {
				none
			}
			location:  loc(&e.location)
		}
	}
	return output
}

pub fn (mut c Component[T]) service_detail(view &string, key &string, client &sdkhost.Client, invocation &sdkhost.InvocationRef) ![]DetailTab {
	c.begin(.details)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	result := c.instance[0].detail(view, key, &ctx) or { return export_error(err) }
	mut output := []DetailTab{cap: result.len}
	for tab in result { output << detail_out(&tab) }
	return output
}

pub fn (mut c Component[T]) commit_check(check &string, draft &sdkhost.CommitDraft, client &sdkhost.Client, invocation &sdkhost.InvocationRef) ![]CommitProblem {
	c.begin(.commit_checks)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	converted := sdkhost.draft_in(draft)
	result := c.instance[0].check(check, &converted, &ctx) or { return export_error(err) }
	mut output := []CommitProblem{cap: result.len}
	for problem in result {
		output << CommitProblem{
			message:  problem.message.clone()
			location: if location := problem.location {
				loc(&location)
			} else {
				none
			}
		}
	}
	return output
}
