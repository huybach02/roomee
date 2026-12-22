import { MigrationInterface, QueryRunner } from "typeorm";

export class AddChat1797835402000 implements MigrationInterface {
    name = 'AddChat1797835402000'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TABLE "conversations" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "workspaceId" uuid NOT NULL, "tenantId" uuid NOT NULL, "lastMessageId" uuid, "lastMessageSeq" bigint NOT NULL DEFAULT '0', "lastPublicMessageId" uuid, "lastPublicMessageSeq" bigint NOT NULL DEFAULT '0', "awaitingReply" boolean NOT NULL DEFAULT false, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "PK_ee34f4f7ced4ec8681f26bf04ef" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_conversations_workspace_awaiting" ON "conversations"  ("workspaceId") WHERE "awaitingReply" = true`);
        await queryRunner.query(`CREATE INDEX "IDX_conversations_tenant_last" ON "conversations"  ("tenantId", "lastPublicMessageSeq") `);
        await queryRunner.query(`CREATE INDEX "IDX_conversations_workspace_last" ON "conversations"  ("workspaceId", "lastMessageSeq") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_conversations_workspace_tenant" ON "conversations"  ("workspaceId", "tenantId") `);
        await queryRunner.query(`CREATE TYPE "public"."conversation_members_joinedvia_enum" AS ENUM('self', 'assigned')`);
        await queryRunner.query(`CREATE TABLE "conversation_members" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "conversationId" uuid NOT NULL, "userId" uuid NOT NULL, "joinedVia" "public"."conversation_members_joinedvia_enum" NOT NULL, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "PK_33146a476696a973a14d931e675" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_conversation_members_user" ON "conversation_members"  ("userId") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_conversation_members_conversation_user" ON "conversation_members"  ("conversationId", "userId") `);
        await queryRunner.query(`CREATE TABLE "conversation_reads" ("conversationId" uuid NOT NULL, "userId" uuid NOT NULL, "lastReadSeq" bigint NOT NULL DEFAULT '0', "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "PK_c3e6dd1d2bf6d8d8e864f207ea7" PRIMARY KEY ("conversationId", "userId"))`);
        await queryRunner.query(`CREATE TYPE "public"."messages_senderrole_enum" AS ENUM('tenant', 'staff', 'landlord', 'system')`);
        await queryRunner.query(`CREATE TYPE "public"."messages_type_enum" AS ENUM('text', 'listing', 'system')`);
        await queryRunner.query(`CREATE TYPE "public"."messages_visibility_enum" AS ENUM('all', 'internal')`);
        await queryRunner.query(`CREATE TABLE "messages" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "seq" bigint GENERATED ALWAYS AS IDENTITY NOT NULL, "conversationId" uuid NOT NULL, "senderId" uuid, "senderRole" "public"."messages_senderrole_enum" NOT NULL, "type" "public"."messages_type_enum" NOT NULL, "visibility" "public"."messages_visibility_enum" NOT NULL DEFAULT 'all', "content" text, "payload" jsonb, "clientId" uuid, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "UQ_c4378a3eb6c431f6eca96e4c0dd" UNIQUE ("seq"), CONSTRAINT "PK_18325f38ae6de43878487eff986" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_messages_conversation_client" ON "messages"  ("conversationId", "clientId") WHERE "clientId" IS NOT NULL`);
        await queryRunner.query(`CREATE INDEX "IDX_messages_conversation_seq" ON "messages"  ("conversationId", "seq") `);
        await queryRunner.query(`CREATE TABLE "message_mentions" ("messageId" uuid NOT NULL, "userId" uuid NOT NULL, "conversationId" uuid NOT NULL, "seq" bigint NOT NULL, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "PK_546e548995339aed3b17c1d9109" PRIMARY KEY ("messageId", "userId"))`);
        await queryRunner.query(`CREATE INDEX "IDX_message_mentions_user_conversation_seq" ON "message_mentions"  ("userId", "conversationId", "seq") `);
        await queryRunner.query(`ALTER TABLE "conversations" ADD CONSTRAINT "FK_ed74afeb8d28f69b76bd09f4105" FOREIGN KEY ("workspaceId") REFERENCES "workspaces"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "conversations" ADD CONSTRAINT "FK_b4c6967d118be0f2483aee38047" FOREIGN KEY ("tenantId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "conversation_members" ADD CONSTRAINT "FK_9a23e356db3cedb8d9725d01d1a" FOREIGN KEY ("conversationId") REFERENCES "conversations"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "conversation_members" ADD CONSTRAINT "FK_b49c970adabf84fd2b013b60a99" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "conversation_reads" ADD CONSTRAINT "FK_ed5265aaed4c674773ed68a4a71" FOREIGN KEY ("conversationId") REFERENCES "conversations"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "conversation_reads" ADD CONSTRAINT "FK_56047f52c60523dbcdddeef61c6" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "messages" ADD CONSTRAINT "FK_e5663ce0c730b2de83445e2fd19" FOREIGN KEY ("conversationId") REFERENCES "conversations"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "messages" ADD CONSTRAINT "FK_2db9cf2b3ca111742793f6c37ce" FOREIGN KEY ("senderId") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "message_mentions" ADD CONSTRAINT "FK_451947229942dee3c31b8b70213" FOREIGN KEY ("messageId") REFERENCES "messages"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "message_mentions" ADD CONSTRAINT "FK_ab04d86f77ec7d208314185f24a" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "message_mentions" DROP CONSTRAINT "FK_ab04d86f77ec7d208314185f24a"`);
        await queryRunner.query(`ALTER TABLE "message_mentions" DROP CONSTRAINT "FK_451947229942dee3c31b8b70213"`);
        await queryRunner.query(`ALTER TABLE "messages" DROP CONSTRAINT "FK_2db9cf2b3ca111742793f6c37ce"`);
        await queryRunner.query(`ALTER TABLE "messages" DROP CONSTRAINT "FK_e5663ce0c730b2de83445e2fd19"`);
        await queryRunner.query(`ALTER TABLE "conversation_reads" DROP CONSTRAINT "FK_56047f52c60523dbcdddeef61c6"`);
        await queryRunner.query(`ALTER TABLE "conversation_reads" DROP CONSTRAINT "FK_ed5265aaed4c674773ed68a4a71"`);
        await queryRunner.query(`ALTER TABLE "conversation_members" DROP CONSTRAINT "FK_b49c970adabf84fd2b013b60a99"`);
        await queryRunner.query(`ALTER TABLE "conversation_members" DROP CONSTRAINT "FK_9a23e356db3cedb8d9725d01d1a"`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP CONSTRAINT "FK_b4c6967d118be0f2483aee38047"`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP CONSTRAINT "FK_ed74afeb8d28f69b76bd09f4105"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_message_mentions_user_conversation_seq"`);
        await queryRunner.query(`DROP TABLE "message_mentions"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_messages_conversation_seq"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_messages_conversation_client"`);
        await queryRunner.query(`DROP TABLE "messages"`);
        await queryRunner.query(`DROP TYPE "public"."messages_visibility_enum"`);
        await queryRunner.query(`DROP TYPE "public"."messages_type_enum"`);
        await queryRunner.query(`DROP TYPE "public"."messages_senderrole_enum"`);
        await queryRunner.query(`DROP TABLE "conversation_reads"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_conversation_members_conversation_user"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_conversation_members_user"`);
        await queryRunner.query(`DROP TABLE "conversation_members"`);
        await queryRunner.query(`DROP TYPE "public"."conversation_members_joinedvia_enum"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_conversations_workspace_tenant"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_conversations_workspace_last"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_conversations_tenant_last"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_conversations_workspace_awaiting"`);
        await queryRunner.query(`DROP TABLE "conversations"`);
    }

}
