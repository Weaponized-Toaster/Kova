package com.tom.peripherals.client;

import net.minecraft.client.renderer.SubmitNodeCollector;
import net.minecraft.client.renderer.blockentity.BlockEntityRenderer;
import net.minecraft.client.renderer.blockentity.BlockEntityRendererProvider;
import net.minecraft.client.renderer.blockentity.state.BlockEntityRenderState;
import net.minecraft.client.renderer.feature.ModelFeatureRenderer;
import net.minecraft.client.renderer.rendertype.RenderTypes;
import net.minecraft.client.renderer.state.level.CameraRenderState;
import net.minecraft.client.renderer.texture.OverlayTexture;
import net.minecraft.core.Direction;
import net.minecraft.resources.Identifier;
import net.minecraft.world.phys.Vec3;

import com.mojang.blaze3d.vertex.PoseStack;
import com.mojang.blaze3d.vertex.PoseStack.Pose;
import com.mojang.blaze3d.vertex.VertexConsumer;
import com.mojang.math.Axis;

import com.tom.peripherals.block.entity.MonitorBlockEntity;
import com.tom.peripherals.screen.TextureCacheImpl;

public class MonitorBlockEntityRenderer implements BlockEntityRenderer<MonitorBlockEntity, MonitorBlockEntityRenderer.State> {

	public static class State extends BlockEntityRenderState {
		private Identifier texture;
		private Direction facing;
	}

	public MonitorBlockEntityRenderer(BlockEntityRendererProvider.Context ctx) {
	}

	@Override
	public State createRenderState() {
		return new State();
	}

	@Override
	public void extractRenderState(MonitorBlockEntity te, State state, float partial, Vec3 camera, ModelFeatureRenderer.CrumblingOverlay breaking) {
		BlockEntityRenderer.super.extractRenderState(te, state, partial, camera, breaking);
		state.texture = null;
		if (te.screen.length == 0)return;
		if (te.clientCache == null)te.clientCache = new TextureCacheImpl(te);
		state.texture = te.clientCache.getTexture();
		state.facing = te.getDirection();
	}

	@Override
	public void submit(State state, PoseStack stack, SubmitNodeCollector collector, CameraRenderState camera) {
		if (state.texture == null)return;
		stack.pushPose();
		Direction facing = state.facing;
		stack.translate(0.5d, 0.5d, 0.5d);
		if (facing.getAxis() != Direction.Axis.Y)
			stack.rotateDegrees(Axis.YP, -facing.toYRot());
		else {
			stack.rotateDegrees(Axis.XP, -facing.getStepY() * 90);
		}
		stack.translate(-0.5d, -0.5d, -0.5d);
		int light = state.lightCoords;
		collector.submitCustomGeometry(stack, RenderTypes.entityTranslucent(state.texture), (pose, buf) -> {
			vertex(pose, buf, 1, 1, light);
			vertex(pose, buf, 0, 1, light);
			vertex(pose, buf, 0, 0, light);
			vertex(pose, buf, 1, 0, light);
		});
		stack.popPose();
	}

	private static void vertex(Pose pose, VertexConsumer buf, float x, float y, int light) {
		buf.addVertex(pose, x, y, 1.001F).setColor(1F, 1F, 1F, 1F).setUv(x, 1 - y).setOverlay(OverlayTexture.NO_OVERLAY).setLight(light)
		.setNormal(pose, 0.0F, 0.0F, 1.0F);
	}
}
